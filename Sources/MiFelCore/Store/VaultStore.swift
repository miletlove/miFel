import Foundation

public final class VaultStore: @unchecked Sendable {
    public let rootURL: URL
    private let fm = FileManager.default
    public private(set) var lastLoadWarnings: [String] = []

    private var entriesRootURL: URL { rootURL.appendingPathComponent("entries", isDirectory: true) }
    private var plansRootURL: URL { rootURL.appendingPathComponent("plans", isDirectory: true) }
    private var mediaRootURL: URL { rootURL.appendingPathComponent("media", isDirectory: true) }
    private var plansFileURL: URL { plansRootURL.appendingPathComponent("plans.json") }

    public init(rootURL: URL) {
        self.rootURL = rootURL
    }

    private func makeEncoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .custom { date, enc in
            var container = enc.singleValueContainer()
            let fmt = ISO8601DateFormatter()
            fmt.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            try container.encode(fmt.string(from: date))
        }
        return encoder
    }

    private func makeDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { dec in
            let container = try dec.singleValueContainer()
            let raw = try container.decode(String.self)
            let frac = ISO8601DateFormatter()
            frac.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let date = frac.date(from: raw) {
                return date
            }
            let plain = ISO8601DateFormatter()
            plain.formatOptions = [.withInternetDateTime]
            if let date = plain.date(from: raw) {
                return date
            }
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Invalid ISO-8601 date: \(raw)")
        }
        return decoder
    }

    public func ensureVaultRootExists() throws {
        if !fm.fileExists(atPath: rootURL.path) {
            try fm.createDirectory(at: rootURL, withIntermediateDirectories: true)
        }
    }

    // MARK: - Corrupt File Protection

    private func isBackupFile(_ url: URL) -> Bool {
        url.lastPathComponent.contains(".corrupt-")
    }

    @discardableResult
    private func backupCorruptedFile(at url: URL) -> URL? {
        guard fm.fileExists(atPath: url.path) else { return nil }
        let stamp = Int(Date().timeIntervalSince1970)
        let stem = url.deletingPathExtension().lastPathComponent
        let ext = url.pathExtension
        let backupName = "\(stem).corrupt-\(stamp)-\(UUID().uuidString.prefix(4).lowercased()).\(ext)"
        let backupURL = url.deletingLastPathComponent().appendingPathComponent(backupName)
        do {
            try fm.moveItem(at: url, to: backupURL)
            return backupURL
        } catch {
            return nil
        }
    }

    // MARK: - Entries

    public func dayFileURL(for dayKey: String) -> URL {
        let year = DateKey.yearKey(from: dayKey)
        return entriesRootURL
            .appendingPathComponent(year, isDirectory: true)
            .appendingPathComponent("\(dayKey).json")
    }

    public func loadAllEntries() -> [Entry] {
        lastLoadWarnings = []
        guard fm.fileExists(atPath: entriesRootURL.path),
              let enumerator = fm.enumerator(
                at: entriesRootURL,
                includingPropertiesForKeys: [.isRegularFileKey],
                options: [.skipsHiddenFiles]
              ) else {
            return []
        }

        let decoder = makeDecoder()
        var all: [Entry] = []

        for case let fileURL as URL in enumerator {
            guard fileURL.pathExtension == "json", !isBackupFile(fileURL) else { continue }
            do {
                let data = try Data(contentsOf: fileURL)
                let dayEntries = try decoder.decode([Entry].self, from: data)
                all.append(contentsOf: dayEntries)
            } catch {
                lastLoadWarnings.append("跳过损坏文件：\(fileURL.lastPathComponent)")
                fputs("[miFel] Warning: skipping unreadable entry file \(fileURL.lastPathComponent): \(error)\n", stderr)
            }
        }

        return all.sorted(by: Self.entrySort)
    }

    private enum DayLoadResult {
        case missing
        case loaded([Entry])
        case corrupted
    }

    private func loadDayEntries(for dayKey: String) -> DayLoadResult {
        let url = dayFileURL(for: dayKey)
        guard fm.fileExists(atPath: url.path) else { return .missing }
        do {
            let data = try Data(contentsOf: url)
            return .loaded(try makeDecoder().decode([Entry].self, from: data))
        } catch {
            fputs("[miFel] Warning: unreadable day file \(url.lastPathComponent): \(error)\n", stderr)
            return .corrupted
        }
    }

    private func writeDayEntries(_ entries: [Entry], for dayKey: String) throws {
        let fileURL = dayFileURL(for: dayKey)
        let yearDir = fileURL.deletingLastPathComponent()

        if entries.isEmpty {
            if fm.fileExists(atPath: fileURL.path) {
                try fm.removeItem(at: fileURL)
            }
            pruneEmptyDirectory(yearDir)
            pruneEmptyDirectory(entriesRootURL)
            return
        }

        try fm.createDirectory(at: yearDir, withIntermediateDirectories: true)
        let sorted = entries.sorted(by: Self.entrySort)
        let data = try makeEncoder().encode(sorted)
        try data.write(to: fileURL, options: .atomic)
    }

    public func saveEntry(_ entry: Entry) throws {
        var dayEntries: [Entry]
        switch loadDayEntries(for: entry.dayKey) {
        case .missing:
            dayEntries = []
        case .loaded(let existing):
            dayEntries = existing
        case .corrupted:
            backupCorruptedFile(at: dayFileURL(for: entry.dayKey))
            dayEntries = []
        }

        if let idx = dayEntries.firstIndex(where: { $0.id == entry.id }) {
            dayEntries[idx] = entry
        } else {
            dayEntries.append(entry)
        }
        try writeDayEntries(dayEntries, for: entry.dayKey)
    }

    public func updateEntry(_ updated: Entry, previous: Entry) throws {
        let oldPaths = Set(previous.allMediaRelativePaths)
        let newPaths = Set(updated.allMediaRelativePaths)
        let removedPaths = oldPaths.subtracting(newPaths)

        var dayEntries: [Entry]
        switch loadDayEntries(for: updated.dayKey) {
        case .missing:
            dayEntries = []
        case .loaded(let existing):
            dayEntries = existing
        case .corrupted:
            backupCorruptedFile(at: dayFileURL(for: updated.dayKey))
            dayEntries = []
        }

        if let idx = dayEntries.firstIndex(where: { $0.id == updated.id }) {
            dayEntries[idx] = updated
        } else {
            dayEntries.append(updated)
        }
        try writeDayEntries(dayEntries, for: updated.dayKey)

        for relPath in removedPaths {
            removeMediaFile(relativePath: relPath)
        }
    }

    public func deleteEntry(_ entry: Entry) throws {
        switch loadDayEntries(for: entry.dayKey) {
        case .missing:
            break
        case .corrupted:
            backupCorruptedFile(at: dayFileURL(for: entry.dayKey))
        case .loaded(var dayEntries):
            dayEntries.removeAll { $0.id == entry.id }
            try writeDayEntries(dayEntries, for: entry.dayKey)
        }

        for relPath in entry.allMediaRelativePaths {
            removeMediaFile(relativePath: relPath)
        }
    }

    // MARK: - Media

    public func saveMediaData(_ data: Data, prefix: String, ext: String, dayKey: String) throws -> String {
        let monthKey = DateKey.monthKey(from: dayKey)
        let monthDir = mediaRootURL.appendingPathComponent(monthKey, isDirectory: true)
        try fm.createDirectory(at: monthDir, withIntermediateDirectories: true)

        let filename = "\(prefix)_\(UUID().uuidString.lowercased()).\(ext)"
        let targetURL = monthDir.appendingPathComponent(filename)
        try data.write(to: targetURL, options: .atomic)
        return "media/\(monthKey)/\(filename)"
    }

    public func importMediaFile(from sourceURL: URL, prefix: String, ext: String, dayKey: String) throws -> String {
        let data = try Data(contentsOf: sourceURL)
        return try saveMediaData(data, prefix: prefix, ext: ext, dayKey: dayKey)
    }

    public func resolveMediaURL(relativePath: String) -> URL {
        rootURL.appendingPathComponent(relativePath).standardizedFileURL
    }

    public func cleanupMediaFiles(_ relativePaths: [String]) {
        for path in relativePaths {
            removeMediaFile(relativePath: path)
        }
    }

    private func isInsideMediaRoot(_ candidate: URL) -> Bool {
        let base = mediaRootURL.standardizedFileURL.path
        let target = candidate.standardizedFileURL.path
        return target.hasPrefix(base + "/")
    }

    private func removeMediaFile(relativePath: String) {
        let fileURL = resolveMediaURL(relativePath: relativePath)
        guard isInsideMediaRoot(fileURL) else { return }
        guard fm.fileExists(atPath: fileURL.path) else { return }
        try? fm.removeItem(at: fileURL)
        pruneEmptyDirectory(fileURL.deletingLastPathComponent())
        pruneEmptyDirectory(mediaRootURL)
    }

    private func pruneEmptyDirectory(_ dirURL: URL) {
        guard dirURL.standardizedFileURL != rootURL.standardizedFileURL else { return }
        guard fm.fileExists(atPath: dirURL.path) else { return }
        guard let contents = try? fm.contentsOfDirectory(atPath: dirURL.path) else { return }
        let nonHidden = contents.filter { !$0.hasPrefix(".") }
        if nonHidden.isEmpty {
            try? fm.removeItem(at: dirURL)
        }
    }

    // MARK: - Plans

    public func loadPlans() -> [PlanItem] {
        guard fm.fileExists(atPath: plansFileURL.path) else { return [] }
        do {
            let data = try Data(contentsOf: plansFileURL)
            return try makeDecoder().decode([PlanItem].self, from: data)
        } catch {
            lastLoadWarnings.append("plans.json 解析失败，已在下次写入前保留备份")
            backupCorruptedFile(at: plansFileURL)
            fputs("[miFel] Warning: unreadable plans.json backed up: \(error)\n", stderr)
            return []
        }
    }

    public func savePlans(_ plans: [PlanItem]) throws {
        if fm.fileExists(atPath: plansFileURL.path),
           let data = try? Data(contentsOf: plansFileURL),
           (try? makeDecoder().decode([PlanItem].self, from: data)) == nil {
            backupCorruptedFile(at: plansFileURL)
        }

        if plans.isEmpty {
            if fm.fileExists(atPath: plansFileURL.path) {
                try fm.removeItem(at: plansFileURL)
            }
            pruneEmptyDirectory(plansRootURL)
            return
        }
        try fm.createDirectory(at: plansRootURL, withIntermediateDirectories: true)
        let data = try makeEncoder().encode(plans)
        try data.write(to: plansFileURL, options: .atomic)
    }

    public func rolloverOverdueDailyPlans(plans: [PlanItem], to todayKey: String) -> (updated: [PlanItem], movedCount: Int) {
        var movedCount = 0
        let updated = plans.map { item -> PlanItem in
            guard item.scope == .daily, !item.isCompleted, item.dateKey < todayKey else {
                return item
            }
            var copy = item
            copy.dateKey = todayKey
            movedCount += 1
            return copy
        }
        return (updated, movedCount)
    }

    // MARK: - Search

    public func searchEntries(_ entries: [Entry], query: String) -> [Entry] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return entries }
        let needle = trimmed.lowercased()
        let cleanedTagNeedle = needle.hasPrefix("#") ? String(needle.dropFirst()) : needle

        return entries.filter { entry in
            if entry.text.lowercased().contains(needle) {
                return true
            }
            return entry.allTags.contains { $0.lowercased().contains(cleanedTagNeedle) }
        }
    }

    public static func entrySort(_ lhs: Entry, _ rhs: Entry) -> Bool {
        if lhs.createdAt != rhs.createdAt { return lhs.createdAt > rhs.createdAt }
        return lhs.id.uuidString > rhs.id.uuidString
    }
}
