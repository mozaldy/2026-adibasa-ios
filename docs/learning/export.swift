import Foundation

// Read the same offline course, vocabulary catalog, character and chat formatter as the iOS app.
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

        let dictData = try Data(contentsOf: URL(fileURLWithPath: "adibasa/Resources/Data/kamus_jawa_indo.json"))
        let dictEntries = try JSONDecoder().decode([DictionaryEntry].self, from: dictData)
        let validation = CurriculumValidator.validate(course: .starter, dictionaryEntries: dictEntries)

        var items: [[String: Any]] = []
        for lesson in LearningCourse.starter.units.flatMap(\.lessons) {
            for challenge in lesson.challenges {
                var cards: [String] = []
                if case let .matchingCards(pairs) = challenge.payload { cards = pairs.map(\.jawa) }
                items.append([
                    "lesson": lesson.id,
                    "id": challenge.id,
                    "target": challenge.wordToLearn ?? "",
                    "assessedSenseIds": challenge.resolvedAssessedSenseIds,
                    "skill": challenge.skill.rawValue,
                    "contextId": challenge.effectiveContextId,
                    "hasRevealingVisualCue": challenge.hasRevealingVisualCue,
                    "cards": cards,
                    "type": challenge.type.rawValue,
                ])
            }
        }

        let units: [[String: Any]] = LearningCourse.starter.units.map { unit in
            [
                "id": unit.id,
                "canonicalId": unit.canonicalId,
                "title": unit.title,
                "revision": unit.catalogRevision,
                "guidePersonaId": unit.guidePersonaId ?? "",
                "handoffPersonaId": unit.handoffPersonaId ?? "",
                "goal": unit.communicativeGoal,
                "lessonCount": unit.lessons.count,
                "requiredSenseIds": unit.requiredSenseIds,
            ]
        }

        let catalog: [[String: Any]] = VocabularyCatalog.allSenses.map { sense in
            [
                "id": sense.id,
                "form": sense.form,
                "dictionaryWord": sense.dictionaryWord,
                "variants": sense.variants,
                "gloss": sense.glossIndonesian,
                "register": sense.register.rawValue,
                "needsNativeReview": sense.reviewStatus.needsReview,
                "reviewNote": sense.reviewStatus.note ?? "",
                "hasOfflinePractice": sense.practiceCard != nil,
                "isCore": VocabularyCatalog.coreSenseIds.contains(sense.id),
            ]
        }

        let payload: [String: Any] = [
            "prompt": prompt,
            "items": items,
            "units": units,
            "catalog": catalog,
            "validationErrors": validation.errors.map { ["code": $0.code, "message": $0.message] },
            "reviewFlaggedSenseIds": validation.reviewFlaggedSenseIds,
            "model": AdibasaModelSpec.filename,
            "sha256": AdibasaModelSpec.expectedSHA256,
        ]
        FileHandle.standardOutput.write(try JSONSerialization.data(withJSONObject: payload))
    }
}
