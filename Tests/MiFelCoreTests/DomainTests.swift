import Foundation
import MiFelCore

enum DomainTests {
    static var allTests: [(String, () throws -> Void)] {
        [
            ("DomainTests.dateKeyRoundTripAndMondayWeekStart", dateKeyRoundTripAndMondayWeekStart),
            ("DomainTests.syntheticTimestampPreservesSelectedDay", syntheticTimestampPreservesSelectedDay),
            ("DomainTests.tagParserChineseAndURLAnchorExclusion", tagParserChineseAndURLAnchorExclusion),
            ("DomainTests.entryKindInferenceAndCodableRoundTrip", entryKindInferenceAndCodableRoundTrip),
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
}
