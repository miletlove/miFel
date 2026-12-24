import Foundation
import MiFelCore

enum DomainTests {
    static var allTests: [(String, () throws -> Void)] {
        [
            ("DomainTests.dateKeyRoundTripAndMondayWeekStart", dateKeyRoundTripAndMondayWeekStart),
            ("DomainTests.syntheticTimestampPreservesSelectedDay", syntheticTimestampPreservesSelectedDay),
            ("DomainTests.tagParserChineseAndURLAnchorExclusion", tagParserChineseAndURLAnchorExclusion),
            ("DomainTests.entryKindInferenceAndCodableRoundTrip", entryKindInferenceAndCodableRoundTrip),
            ("DomainTests.legacyV1EntryJSONDecodesWithoutPinnedOrMood", legacyV1EntryJSONDecodesWithoutPinnedOrMood),
            ("DomainTests.markdownExporterFormatsEntriesAndPlans", markdownExporterFormatsEntriesAndPlans),
        ]
    }

    private static var fixedCalendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 8 * 3600)!
        cal.firstWeekday = 2 // Monday
        return cal
    }

    static func dateKeyRoundTripAndMondayWeekStart() throws {
        let cal = fixedCalendar
        let sunday = DateKey.date(from: "2026-12-27", calendar: cal)
        try expect(sunday != nil, "sunday parsed")
        try expectEqual(DateKey.string(from: sunday!, calendar: cal), "2026-12-27")
        try expectEqual(DateKey.yearKey(from: "2026-12-27"), "2026")
        try expectEqual(DateKey.monthKey(from: "2026-12-27"), "2026-12")
        try expectEqual(DateKey.weekStartKey(for: sunday!, calendar: cal), "2026-12-21")

        let monday = DateKey.date(from: "2026-12-21", calendar: cal)!
        try expectEqual(DateKey.weekStartKey(for: monday, calendar: cal), "2026-12-21")

        let thursday = DateKey.date(from: "2026-12-24", calendar: cal)!
        try expectEqual(DateKey.weekStartKey(for: thursday, calendar: cal), "2026-12-21")
    }

    static func syntheticTimestampPreservesSelectedDay() throws {
        let cal = fixedCalendar
        let synthetic = DateKey.syntheticTimestamp(on: "2026-12-20", timeOfDay: Date(), calendar: cal)
        try expectEqual(DateKey.string(from: synthetic, calendar: cal), "2026-12-20")
    }

    static func tagParserChineseAndURLAnchorExclusion() throws {
        let sample = "今天做了 #工作、#学习 标签：#AI_笔记 「#深度思考」 参考 https://a.com/#sec # #工作 #2026计划!"
        let extracted = TagParser.extractInlineTags(from: sample)
        try expectEqual(extracted, ["工作", "学习", "AI_笔记", "深度思考", "2026计划"])

        let merged = TagParser.mergedTags(text: sample, manualTags: [" 工作 ", "# 随想 ", ""])
        try expectEqual(merged, ["工作", "学习", "AI_笔记", "深度思考", "2026计划", "随想"])
    }

    static func entryKindInferenceAndCodableRoundTrip() throws {
        let audio = AudioAttachment(relativePath: "media/2026-12/aud_1.m4a", duration: 12.5)
        let img = ImageAttachment(relativePath: "media/2026-12/img_1.jpg", width: 800, height: 600)

        try expectEqual(Entry.inferredKind(text: "hello", audio: nil, images: []), .text)
        try expectEqual(Entry.inferredKind(text: "语音简述", audio: audio, images: []), .voice)
        try expectEqual(Entry.inferredKind(text: "看图", audio: nil, images: [img]), .photo)
        try expectEqual(Entry.inferredKind(text: "全都有", audio: audio, images: [img]), .mixed)

        let entry = Entry(
            dayKey: "2026-12-24",
            text: "晨间随记 #思考",
            manualTags: ["日常"],
            audio: audio,
            images: [img]
        )
        try expectEqual(entry.kind, .mixed)
        try expectEqual(entry.allTags, ["思考", "日常"])

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(entry)

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(Entry.self, from: data)
        try expectEqual(decoded.id, entry.id)
        try expectEqual(decoded.allTags, ["思考", "日常"])
        try expectEqual(decoded.audio, audio)
        try expectEqual(decoded.images, [img])
    }

    static func legacyV1EntryJSONDecodesWithoutPinnedOrMood() throws {
        let legacyJSON = """
        {
          "createdAt": "2026-12-24T01:23:45Z",
          "dayKey": "2026-12-24",
          "id": "22222222-2222-2222-2222-222222222222",
          "images": [],
          "kind": "text",
          "manualTags": ["旧版"],
          "text": "兼容 v1.0.0 记录",
          "updatedAt": "2026-12-24T01:23:45Z"
        }
        """
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let entry = try decoder.decode(Entry.self, from: Data(legacyJSON.utf8))
        try expectEqual(entry.text, "兼容 v1.0.0 记录")
        try expectEqual(entry.isPinned, false)
        try expectEqual(entry.mood, nil)
    }

    static func markdownExporterFormatsEntriesAndPlans() throws {
        let e1 = Entry(
            dayKey: "2026-12-24",
            text: "完成图标重绘 #设计",
            manualTags: ["miFel"],
            isPinned: true,
            mood: "专注"
        )
        let p1 = PlanItem(title: "发布 v1.1.0", scope: .daily, dateKey: "2026-12-24", isCompleted: false)
        let p2 = PlanItem(title: "修复程序坞呼出", scope: .daily, dateKey: "2026-12-24", isCompleted: true)

        let md = MarkdownExporter.export(title: "2026-12-24", entries: [e1], plans: [p1, p2])
        try expect(md.contains("# 2026-12-24"), "contains heading")
        try expect(md.contains("完成图标重绘"), "contains entry text")
        try expect(md.contains("专注"), "contains mood")
        try expect(md.contains("#设计"), "contains tag")
        try expect(md.contains("- [ ] 发布 v1.1.0"), "contains open plan")
        try expect(md.contains("- [x] 修复程序坞呼出"), "contains completed plan")
    }
}
