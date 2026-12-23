import Foundation
import MiFelCore

enum VaultStoreTests {
    static var allTests: [(String, () throws -> Void)] {
        [
            ("VaultStoreTests.saveLoadAndAtomicUpdateEntry", saveLoadAndAtomicUpdateEntry),
            ("VaultStoreTests.deleteEntryCleansMediaAndPrunesEmptyFilesAndDirs", deleteEntryCleansMediaAndPrunesEmptyFilesAndDirs),
            ("VaultStoreTests.updateEntryDeletesRemovedAttachmentOnly", updateEntryDeletesRemovedAttachmentOnly),
            ("VaultStoreTests.corruptedJSONFileIsSkippedSafely", corruptedJSONFileIsSkippedSafely),
            ("VaultStoreTests.corruptedFileIsBackedUpBeforeWriteNotWiped", corruptedFileIsBackedUpBeforeWriteNotWiped),
            ("VaultStoreTests.fractionalSecondsISO8601DecodesCleanly", fractionalSecondsISO8601DecodesCleanly),
            ("VaultStoreTests.pathTraversalMediaPathIsNotDeletedOutsideVault", pathTraversalMediaPathIsNotDeletedOutsideVault),
            ("VaultStoreTests.rolloverOverdueDailyPlansMovesAcrossMultiDayGap", rolloverOverdueDailyPlansMovesAcrossMultiDayGap),
            ("VaultStoreTests.globalSearchMatchesTextAndTags", globalSearchMatchesTextAndTags),
        ]
    }

    private static func makeTempVault() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("miFel-test-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    static func saveLoadAndAtomicUpdateEntry() throws {
        let root = try makeTempVault()
        defer { try? FileManager.default.removeItem(at: root) }
        let store = VaultStore(rootURL: root)

        let entry = Entry(dayKey: "2026-12-24", text: "今天天气不错 #生活", manualTags: ["随想"])
        try store.saveEntry(entry)

        let expectedFile = root.appendingPathComponent("entries/2026/2026-12-24.json")
        try expect(FileManager.default.fileExists(atPath: expectedFile.path), "day json exists")

        let loaded = store.loadAllEntries()
        try expectEqual(loaded.count, 1)
        try expectEqual(loaded[0].id, entry.id)
        try expectEqual(loaded[0].allTags, ["生活", "随想"])
    }

    static func deleteEntryCleansMediaAndPrunesEmptyFilesAndDirs() throws {
        let root = try makeTempVault()
        defer { try? FileManager.default.removeItem(at: root) }
        let store = VaultStore(rootURL: root)

        let audRel = try store.saveMediaData(Data([0x01, 0x02]), prefix: "aud", ext: "m4a", dayKey: "2026-12-24")
        let imgRel = try store.saveMediaData(Data([0xFF, 0xD8]), prefix: "img", ext: "jpg", dayKey: "2026-12-24")
        let entry = Entry(
            dayKey: "2026-12-24",
            text: "语音加图片",
            audio: AudioAttachment(relativePath: audRel, duration: 5.0),
            images: [ImageAttachment(relativePath: imgRel, width: 100, height: 100)]
        )
        try store.saveEntry(entry)

        try expect(FileManager.default.fileExists(atPath: store.resolveMediaURL(relativePath: audRel).path), "audio exists")
        try expect(FileManager.default.fileExists(atPath: store.resolveMediaURL(relativePath: imgRel).path), "image exists")

        try store.deleteEntry(entry)

        try expect(!FileManager.default.fileExists(atPath: store.resolveMediaURL(relativePath: audRel).path), "audio cleaned")
        try expect(!FileManager.default.fileExists(atPath: store.resolveMediaURL(relativePath: imgRel).path), "image cleaned")
        try expect(!FileManager.default.fileExists(atPath: root.appendingPathComponent("media/2026-12").path), "empty media month pruned")
        try expect(!FileManager.default.fileExists(atPath: root.appendingPathComponent("entries/2026/2026-12-24.json").path), "empty day json removed")
        try expect(!FileManager.default.fileExists(atPath: root.appendingPathComponent("entries/2026").path), "empty year dir pruned")
        try expectEqual(store.loadAllEntries().count, 0)
    }

    static func updateEntryDeletesRemovedAttachmentOnly() throws {
        let root = try makeTempVault()
        defer { try? FileManager.default.removeItem(at: root) }
        let store = VaultStore(rootURL: root)

        let img1Path = try store.saveMediaData(Data([1]), prefix: "img", ext: "jpg", dayKey: "2026-12-24")
        let img2Path = try store.saveMediaData(Data([2]), prefix: "img", ext: "jpg", dayKey: "2026-12-24")
        let img1 = ImageAttachment(relativePath: img1Path, width: 10, height: 10)
        let img2 = ImageAttachment(relativePath: img2Path, width: 10, height: 10)

        let original = Entry(dayKey: "2026-12-24", text: "两张图", images: [img1, img2])
        try store.saveEntry(original)

        var edited = original
        edited.text = "只留第二张"
        edited.images = [img2]
        edited.kind = Entry.inferredKind(text: edited.text, audio: edited.audio, images: edited.images)
        try store.updateEntry(edited, previous: original)

        try expect(!FileManager.default.fileExists(atPath: store.resolveMediaURL(relativePath: img1Path).path), "removed img1 deleted")
        try expect(FileManager.default.fileExists(atPath: store.resolveMediaURL(relativePath: img2Path).path), "retained img2 kept")

        let loaded = store.loadAllEntries()
        try expectEqual(loaded.count, 1)
        try expectEqual(loaded[0].images, [img2])
        try expectEqual(loaded[0].text, "只留第二张")
    }

    static func corruptedJSONFileIsSkippedSafely() throws {
        let root = try makeTempVault()
        defer { try? FileManager.default.removeItem(at: root) }
        let store = VaultStore(rootURL: root)

        let valid = Entry(dayKey: "2026-12-24", text: "正常记录")
        try store.saveEntry(valid)

        let corruptFile = root.appendingPathComponent("entries/2026/2026-12-20.json")
        try Data("{not-valid-json".utf8).write(to: corruptFile)

        let loaded = store.loadAllEntries()
        try expectEqual(loaded.count, 1)
        try expectEqual(loaded[0].id, valid.id)
    }

    static func corruptedFileIsBackedUpBeforeWriteNotWiped() throws {
        let root = try makeTempVault()
        defer { try? FileManager.default.removeItem(at: root) }
        let store = VaultStore(rootURL: root)

        let yearDir = root.appendingPathComponent("entries/2026", isDirectory: true)
        try FileManager.default.createDirectory(at: yearDir, withIntermediateDirectories: true)
        let corruptDayURL = yearDir.appendingPathComponent("2026-12-24.json")
        try Data("{corrupt-day-data".utf8).write(to: corruptDayURL)

        let newEntry = Entry(dayKey: "2026-12-24", text: "新随记")
        try store.saveEntry(newEntry)

        let files = try FileManager.default.contentsOfDirectory(atPath: yearDir.path)
        let backupExists = files.contains { $0.hasPrefix("2026-12-24.corrupt-") && $0.hasSuffix(".json") }
        try expect(backupExists, "corrupt day json must be backed up before overwrite")
        try expectEqual(store.loadAllEntries().count, 1)
    }

    static func fractionalSecondsISO8601DecodesCleanly() throws {
        let root = try makeTempVault()
        defer { try? FileManager.default.removeItem(at: root) }
        let store = VaultStore(rootURL: root)

        let yearDir = root.appendingPathComponent("entries/2026", isDirectory: true)
        try FileManager.default.createDirectory(at: yearDir, withIntermediateDirectories: true)
        let rawJSON = """
        [
          {
            "createdAt": "2026-12-24T01:23:45.678Z",
            "dayKey": "2026-12-24",
            "id": "11111111-1111-1111-1111-111111111111",
            "images": [],
            "kind": "text",
            "manualTags": [],
            "text": "带毫秒时间",
            "updatedAt": "2026-12-24T01:23:45.678Z"
          }
        ]
        """
        try Data(rawJSON.utf8).write(to: yearDir.appendingPathComponent("2026-12-24.json"))

        let loaded = store.loadAllEntries()
        try expectEqual(loaded.count, 1)
        try expectEqual(loaded[0].text, "带毫秒时间")
    }

    static func pathTraversalMediaPathIsNotDeletedOutsideVault() throws {
        let outerDir = try makeTempVault()
        defer { try? FileManager.default.removeItem(at: outerDir) }
        let vaultRoot = outerDir.appendingPathComponent("vault", isDirectory: true)
        try FileManager.default.createDirectory(at: vaultRoot, withIntermediateDirectories: true)
        let victim = outerDir.appendingPathComponent("victim.txt")
        try Data("keep".utf8).write(to: victim)

        let store = VaultStore(rootURL: vaultRoot)
        let entry = Entry(
            dayKey: "2026-12-24",
            text: "malformed path",
            audio: AudioAttachment(relativePath: "../victim.txt", duration: 1)
        )
        try store.saveEntry(entry)
        try store.deleteEntry(entry)

        try expect(FileManager.default.fileExists(atPath: victim.path), "file outside vault media root must never be deleted")
    }

    static func rolloverOverdueDailyPlansMovesAcrossMultiDayGap() throws {
        let root = try makeTempVault()
        defer { try? FileManager.default.removeItem(at: root) }
        let store = VaultStore(rootURL: root)

        let oldIncomplete = PlanItem(title: "周五遗留", scope: .daily, dateKey: "2026-12-18", isCompleted: false)
        let yestIncomplete = PlanItem(title: "昨日未完", scope: .daily, dateKey: "2026-12-23", isCompleted: false)
        let yestDone = PlanItem(title: "昨日已完成", scope: .daily, dateKey: "2026-12-23", isCompleted: true)
        let weekly = PlanItem(title: "上周周计划", scope: .weekly, dateKey: "2026-12-14", isCompleted: false)
        let future = PlanItem(title: "明日计划", scope: .daily, dateKey: "2026-12-25", isCompleted: false)

        let (updated, movedCount) = store.rolloverOverdueDailyPlans(
            plans: [oldIncomplete, yestIncomplete, yestDone, weekly, future],
            to: "2026-12-24"
        )
        try expectEqual(movedCount, 2)
        try expectEqual(updated.first(where: { $0.id == oldIncomplete.id })?.dateKey, "2026-12-24")
        try expectEqual(updated.first(where: { $0.id == yestIncomplete.id })?.dateKey, "2026-12-24")
        try expectEqual(updated.first(where: { $0.id == yestDone.id })?.dateKey, "2026-12-23")
        try expectEqual(updated.first(where: { $0.id == weekly.id })?.dateKey, "2026-12-14")
        try expectEqual(updated.first(where: { $0.id == future.id })?.dateKey, "2026-12-25")

        try store.savePlans(updated)
        try expectEqual(store.loadPlans().count, 5)
    }

    static func globalSearchMatchesTextAndTags() throws {
        let root = try makeTempVault()
        defer { try? FileManager.default.removeItem(at: root) }
        let store = VaultStore(rootURL: root)

        let e1 = Entry(dayKey: "2026-12-22", text: "今天喝了拿铁", manualTags: ["咖啡"])
        let e2 = Entry(dayKey: "2026-12-24", text: "重构 SwiftUI 布局 #开发")
        let e3 = Entry(dayKey: "2026-12-24", text: "普通日常")

        let byTag = store.searchEntries([e1, e2, e3], query: "咖啡")
        try expectEqual(byTag.map(\.id), [e1.id])

        let byTextCaseInsensitive = store.searchEntries([e1, e2, e3], query: "swiftui")
        try expectEqual(byTextCaseInsensitive.map(\.id), [e2.id])
    }
}
