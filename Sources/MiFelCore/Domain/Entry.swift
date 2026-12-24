import Foundation

public enum EntryKind: String, Codable, Equatable, Sendable {
    case text
    case voice
    case photo
    case mixed
}

public struct AudioAttachment: Codable, Equatable, Sendable {
    public var relativePath: String
    public var duration: TimeInterval

    public init(relativePath: String, duration: TimeInterval) {
        self.relativePath = relativePath
        self.duration = duration
    }
}

public struct ImageAttachment: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID
    public var relativePath: String
    public var width: Int
    public var height: Int

    public init(id: UUID = UUID(), relativePath: String, width: Int, height: Int) {
        self.id = id
        self.relativePath = relativePath
        self.width = width
        self.height = height
    }
}

public struct Entry: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID
    public var createdAt: Date
    public var updatedAt: Date
    public var dayKey: String
    public var kind: EntryKind
    public var text: String
    public var manualTags: [String]
    public var audio: AudioAttachment?
    public var images: [ImageAttachment]
    public var isPinned: Bool
    public var mood: String?

    public var allTags: [String] {
        TagParser.mergedTags(text: text, manualTags: manualTags)
    }

    public var allMediaRelativePaths: [String] {
        var paths: [String] = []
        if let audio { paths.append(audio.relativePath) }
        paths.append(contentsOf: images.map(\.relativePath))
        return paths
    }

    public static func inferredKind(text: String, audio: AudioAttachment?, images: [ImageAttachment]) -> EntryKind {
        let hasAudio = audio != nil
        let hasImages = !images.isEmpty
        switch (hasAudio, hasImages) {
        case (true, true): return .mixed
        case (true, false): return .voice
        case (false, true): return .photo
        case (false, false): return .text
        }
    }

    public init(
        id: UUID = UUID(),
        createdAt: Date = Date(),
        updatedAt: Date? = nil,
        dayKey: String,
        text: String,
        manualTags: [String] = [],
        audio: AudioAttachment? = nil,
        images: [ImageAttachment] = [],
        isPinned: Bool = false,
        mood: String? = nil
    ) {
        self.id = id
        self.createdAt = createdAt
        self.updatedAt = updatedAt ?? createdAt
        self.dayKey = dayKey
        self.text = text
        self.manualTags = manualTags
        self.audio = audio
        self.images = images
        self.isPinned = isPinned
        self.mood = mood
        self.kind = Self.inferredKind(text: text, audio: audio, images: images)
    }

    private enum CodingKeys: String, CodingKey {
        case id, createdAt, updatedAt, dayKey, kind, text, manualTags, audio, images, isPinned, mood
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decode(UUID.self, forKey: .id)
        self.createdAt = try container.decode(Date.self, forKey: .createdAt)
        self.updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt) ?? self.createdAt
        self.dayKey = try container.decode(String.self, forKey: .dayKey)
        self.text = try container.decode(String.self, forKey: .text)
        self.manualTags = try container.decodeIfPresent([String].self, forKey: .manualTags) ?? []
        self.audio = try container.decodeIfPresent(AudioAttachment.self, forKey: .audio)
        self.images = try container.decodeIfPresent([ImageAttachment].self, forKey: .images) ?? []
        self.isPinned = try container.decodeIfPresent(Bool.self, forKey: .isPinned) ?? false
        self.mood = try container.decodeIfPresent(String.self, forKey: .mood)
        self.kind = try container.decodeIfPresent(EntryKind.self, forKey: .kind)
            ?? Self.inferredKind(text: self.text, audio: self.audio, images: self.images)
    }
}
