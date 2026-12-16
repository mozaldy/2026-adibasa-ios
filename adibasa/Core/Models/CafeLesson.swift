import Foundation

/// A short authored conversation. The same turns drive the lesson, dictionary
/// replays and offline practice, independent of the selected free-chat partner.
nonisolated enum CafeLesson {
    static let id = "adibasa_cafe_01"
    static let title = "Di Kafe bersama Wulan"

    enum Scene: String, Sendable {
        case already = "cafe_wis"
        case notYet = "cafe_durung"
        case bima = "cafe_bima"

        var prompt: String { "Wis ngombe?" }
        var reply: String? {
            switch self {
            case .already: "Wis."
            case .notYet: "Durung."
            case .bima: nil
            }
        }

        var explanation: String {
            switch self {
            case .already: "“Wis” berarti “sudah”. Wulan sudah minum."
            case .notYet: "“Durung” berarti “belum”. Wulan belum minum."
            case .bima: "“Wis ngombe?” berarti “Sudah minum?”"
            }
        }

        var description: String {
            switch self {
            case .already: "Wulan minum lewat sedotan, lalu tersenyum."
            case .notYet: "Wulan tersenyum. Minumannya masih utuh."
            case .bima: "Bima tersenyum dan bertanya."
            }
        }
    }

    enum Reply: String, Sendable, Identifiable {
        case already = "wis"
        case notYet = "durung"

        var id: String { rawValue }
        var meaning: String { self == .already ? "sudah" : "belum" }
        var example: String { self == .already ? "Wis." : "Durung." }
        var instruction: String { "Jawab dalam bahasa Jawa bahwa kamu \(meaning) minum." }

        // Match whole utterances so a conflicting or unknown reply never
        // passes a substring check. Leave unrecognized variants ungraded.
        static func recognize(_ text: String) -> Self? {
            var words = text.lowercased()
                .trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: ".,!")))
                .split(whereSeparator: \.isWhitespace)
            if words.first == "aku" { words.removeFirst() }
            if words.last == "ngombe" { words.removeLast() }
            guard words.count == 1, let token = words.first else { return nil }
            switch token {
            case "wis", "wes": return .already
            case "durung": return .notYet
            default: return nil
            }
        }
    }

    static func replay(for word: String) -> Scene? {
        switch word.lowercased() {
        case "wis", "ngombe": .already
        case "durung": .notYet
        default: nil
        }
    }

    static func practice(for word: String) -> Reply? {
        guard let scene = replay(for: word) else { return nil }
        return scene == .already ? .already : .notYet
    }

    static func recognition(_ answer: Reply, order: Int) -> Challenge {
        let senseId = answer == .already ? "ar.adv.wis" : "ar.adv.durung"
        return Challenge(
            id: "\(id)-\(order)",
            order: order,
            question: "Apa maksud Wulan?",
            instruction: answer == .already ? "Di kafe bersama Wulan" : "Di lain hari, minuman baru tiba",
            type: .multipleChoice,
            wordToLearn: answer.rawValue,
            payload: .multipleChoice(options: [
                ChallengeOption(text: "Sudah minum", correct: answer == .already),
                ChallengeOption(text: "Belum minum", correct: answer == .notYet),
            ]),
            scene: answer == .already ? .already : .notYet,
            assessedSenseIds: [senseId, "ar.verb.ngombe"],
            skill: .supportedPractice,
            contextId: "cafe_visual_\(answer.rawValue)",
            speakerPersonaId: "char_wulan",
            dialogueLine: "Wis ngombe? — \(answer == .already ? "Wis." : "Durung.")",
            dialogueTranslation: answer == .already ? "Sudah minum?" : nil,
            hasRevealingVisualCue: true
        )
    }

    static func conversation(_ answer: Reply, order: Int) -> Challenge {
        let senseId = answer == .already ? "ar.adv.wis" : "ar.adv.durung"
        return Challenge(
            id: "\(id)-\(order)",
            order: order,
            question: answer.instruction,
            instruction: "Sekarang giliranmu",
            type: .reply,
            wordToLearn: "ngombe",
            payload: .reply(answer),
            scene: .bima,
            assessedSenseIds: [senseId],
            supportingSenseIds: ["ar.verb.ngombe"],
            skill: .unaidedProduction,
            contextId: "cafe_bima_prod_\(answer.rawValue)",
            speakerPersonaId: "char_bima",
            dialogueLine: "Wis ngombe?",
            dialogueTranslation: nil,
            hasRevealingVisualCue: false
        )
    }

    static let lesson = Lesson(
        id: id,
        order: 2,
        title: title,
        newChallengeCount: 3,
        srsChallengeCount: 0,
        challenges: [recognition(.already, order: 1), recognition(.notYet, order: 2),
                     conversation(.notYet, order: 3)],
        communicativeGoal: "Membedakan “wis” (sudah) dan “durung” (belum) lewat adegan kafe bersama Wulan, lalu membalas Bima tanpa petunjuk gelas.",
        speakerPersonaId: "char_wulan"
    )
    static func practiceLesson(_ answer: Reply) -> Lesson {
        Lesson(
            id: "\(id)_practice",
            order: 1,
            title: "Latihan bersama Bima",
            newChallengeCount: 1,
            srsChallengeCount: 0,
            challenges: [conversation(answer, order: 1)],
            communicativeGoal: "Menjawab pertanyaan Bima tentang minum tanpa bantuan gambar.",
            speakerPersonaId: "char_bima"
        )
    }
}

extension LearningCourse {
    /// Keep the bundled scene available when Firestore replaces the starter.
    /// Leave all published lesson IDs and the relative order of their stops intact.
    nonisolated func includingCafe() -> Self {
        guard let first = units.first, !first.lessons.isEmpty,
              !units.contains(where: { $0.lessons.contains { $0.id == CafeLesson.id } }) else { return self }
        var lessons = first.lessons
        lessons.insert(CafeLesson.lesson, at: 1)
        let updated = JourneyUnit(
            id: first.id,
            canonicalId: first.canonicalId,
            title: first.title,
            landscape: first.landscape,
            lessons: lessons,
            catalogRevision: first.catalogRevision,
            communicativeGoal: first.communicativeGoal,
            guidePersonaId: first.guidePersonaId,
            handoffPersonaId: first.handoffPersonaId,
            requiredSenseIds: first.requiredSenseIds,
            supportingSenseIds: first.supportingSenseIds,
            legacyLessonIds: first.legacyLessonIds
        )
        return Self(title: title, units: [updated] + units.dropFirst(), isOffline: isOffline)
    }
}
