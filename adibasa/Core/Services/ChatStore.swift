import Foundation

/// Persists per-persona chat conversations, editable "Tentang Kamu" user memory facts,
/// and AdibasaLM v3 generation settings locally on device.
@Observable
final class ChatStore {
    private(set) var conversations: [String: [ChatMessage]] = [:]
    private(set) var userFacts: [String] = []
    var generationSettings: GenerationSettings {
        didSet { persistSettings() }
    }

    private let defaults: UserDefaults
    private let conversationsKey = "adibasa.v2.chat.conversations"
    private let factsKey = "adibasa.v2.chat.userFacts"
    private let settingsKey = "adibasa.v2.chat.generationSettings"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: conversationsKey),
           let decoded = try? JSONDecoder().decode([String: [ChatMessage]].self, from: data) {
            self.conversations = decoded
        }
        if let facts = defaults.stringArray(forKey: factsKey) {
            self.userFacts = facts
        }
        if let data = defaults.data(forKey: settingsKey),
           let decoded = try? JSONDecoder().decode(GenerationSettings.self, from: data) {
            self.generationSettings = decoded
        } else {
            self.generationSettings = .default
        }
    }

    // MARK: - Messages

    func messages(for personaId: String) -> [ChatMessage] {
        conversations[personaId] ?? []
    }

    @discardableResult
    func appendMessage(_ message: ChatMessage, personaId: String) -> ChatMessage {
        var list = conversations[personaId] ?? []
        list.append(message)
        conversations[personaId] = list
        persistConversations()
        return message
    }

    func updateMessageText(id: UUID, text: String, personaId: String, persist: Bool = false) {
        guard var list = conversations[personaId],
              let idx = list.firstIndex(where: { $0.id == id }) else { return }
        list[idx].text = text
        conversations[personaId] = list
        if persist {
            persistConversations()
        }
    }

    func removeMessage(id: UUID, personaId: String) {
        guard var list = conversations[personaId] else { return }
        list.removeAll { $0.id == id }
        conversations[personaId] = list
        persistConversations()
    }

    func clearConversation(for personaId: String) {
        conversations[personaId] = []
        persistConversations()
    }

    func clearAllConversations() {
        conversations = [:]
        persistConversations()
    }

    func saveNow() {
        persistConversations()
    }

    // MARK: - User Memory Facts ("Tentang Kamu")

    func addFact(_ raw: String) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        guard !userFacts.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame }) else { return }
        userFacts.append(trimmed)
        defaults.set(userFacts, forKey: factsKey)
    }

    func updateFact(at index: Int, to raw: String) {
        guard userFacts.indices.contains(index) else { return }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            removeFact(at: index)
            return
        }
        userFacts[index] = trimmed
        defaults.set(userFacts, forKey: factsKey)
    }

    func removeFact(at index: Int) {
        guard userFacts.indices.contains(index) else { return }
        userFacts.remove(at: index)
        defaults.set(userFacts, forKey: factsKey)
    }

    func clearFacts() {
        userFacts = []
        defaults.set(userFacts, forKey: factsKey)
    }

    func resetGenerationSettings() {
        generationSettings = .default
    }

    private func persistConversations() {
        if let data = try? JSONEncoder().encode(conversations) {
            defaults.set(data, forKey: conversationsKey)
        }
    }

    private func persistSettings() {
        if let data = try? JSONEncoder().encode(generationSettings) {
            defaults.set(data, forKey: settingsKey)
        }
    }
}
