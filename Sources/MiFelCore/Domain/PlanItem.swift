import Foundation

public enum PlanScope: String, Codable, Equatable, Sendable, CaseIterable {
    case daily
    case weekly
}

public struct PlanItem: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID
    public var title: String
    public var scope: PlanScope
    public var dateKey: String
    public var isCompleted: Bool
    public var createdAt: Date
    public var completedAt: Date?
    public var sourceEntryId: UUID?
    public var sourceEntryDayKey: String?

    public init(
        id: UUID = UUID(),
        title: String,
        scope: PlanScope,
        dateKey: String,
        isCompleted: Bool = false,
        createdAt: Date = Date(),
        completedAt: Date? = nil,
        sourceEntryId: UUID? = nil,
        sourceEntryDayKey: String? = nil
    ) {
        self.id = id
        self.title = title
        self.scope = scope
        self.dateKey = dateKey
        self.isCompleted = isCompleted
        self.createdAt = createdAt
        self.completedAt = completedAt
        self.sourceEntryId = sourceEntryId
        self.sourceEntryDayKey = sourceEntryDayKey
    }
}
