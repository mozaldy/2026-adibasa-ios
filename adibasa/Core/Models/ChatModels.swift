import Foundation

nonisolated enum ChatRole: String, Codable, Hashable, Sendable {
    case user
    case assistant
}

nonisolated struct ChatMessage: Codable, Identifiable, Hashable, Sendable {
    let id: UUID
    let role: ChatRole
    var text: String
    let createdAt: Date

    init(
        id: UUID = UUID(),
        role: ChatRole,
        text: String,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.role = role
        self.text = text
        self.createdAt = createdAt
    }
}

nonisolated struct GenerationSettings: Codable, Equatable, Sendable {
    var temperature: Float = 0.6
    var topP: Float = 0.9
    var repeatPenalty: Float = 1.08
    var maxTokens: Int = 160
    var contextWindowMessages: Int = 10
    var contextLength: Int32 = 2048

    static let `default` = GenerationSettings()
}
