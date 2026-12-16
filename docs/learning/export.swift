import Foundation

// Read the same offline course, character and chat formatter as the iOS app.
@main enum Export {
    static func main() throws {
        let path = URL(fileURLWithPath: "adibasa/Resources/Data/personas_arekan.json")
        let characters = try JSONDecoder().decode([ArekanPersona].self, from: Data(contentsOf: path))
        guard let wulan = characters.first(where: { $0.id == "char_wulan" }) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        let system = AdibasaPromptBuilder.buildSystemPrompt(persona: wulan, userFacts: [])
        let prompt = AdibasaPromptBuilder.formatGemma4Prompt(systemPrompt: system, messages: [
            ChatMessage(role: .user, text: "__USER__")
        ])
        var items: [[String: Any]] = []
        for lesson in LearningCourse.starter.units.flatMap(\.lessons) {
            for challenge in lesson.challenges {
                var cards: [String] = []
                if case let .matchingCards(pairs) = challenge.payload { cards = pairs.map(\.jawa) }
                items.append(["lesson": lesson.id, "id": challenge.id, "target": challenge.wordToLearn ?? "",
                              "cards": cards, "type": challenge.type.rawValue])
            }
        }
        let payload: [String: Any] = ["prompt": prompt, "items": items, "model": AdibasaModelSpec.filename,
                                      "sha256": AdibasaModelSpec.expectedSHA256]
        FileHandle.standardOutput.write(try JSONSerialization.data(withJSONObject: payload))
    }
}
