import Foundation

// MARK: - Sections, Units, Lessons, Challenges (Firestore-compatible + Offline Starter Curriculum)

nonisolated struct LearningSection: Identifiable, Hashable, Sendable {
    let id: String
    let order: Int
    let title: String
    let description: String
    let backgroundImagePath: String?

    var mapAssetName: String {
        if let path = backgroundImagePath, !path.isEmpty {
            let base = (path as NSString).deletingPathExtension
            if base.hasPrefix("Maps/") { return base }
            return "Maps/\(base)"
        }
        return order.isMultiple(of: 2) ? "Maps/peta_bagian_2" : "Maps/peta_bagian_1"
    }

    static func decode(documentId: String, data: [String: Any]) -> LearningSection {
        LearningSection(
            id: documentId,
            order: (data["order"] as? Int) ?? 0,
            title: (data["title"] as? String) ?? "Bagian",
            description: (data["description"] as? String) ?? "",
            backgroundImagePath: data["background_image_path"] as? String
        )
    }
}

nonisolated struct LearningUnit: Identifiable, Hashable, Sendable {
    let id: String
    let order: Int
    let title: String
    let description: String
    let reviewLessonId: String?
    var landscape: JourneyLandscape? = nil
    var catalogRevision: Int = 1
    var communicativeGoal: String = ""
    var guidePersonaId: String? = nil
    var handoffPersonaId: String? = nil
    var requiredSenseIds: [String] = []
    var supportingSenseIds: [String] = []
    var legacyLessonIds: [String] = []

    static func decode(documentId: String, data: [String: Any]) -> LearningUnit {
        LearningUnit(
            id: documentId,
            order: (data["order"] as? Int) ?? 0,
            title: (data["title"] as? String) ?? "Unit",
            description: (data["description"] as? String) ?? "",
            reviewLessonId: data["review_lesson_id"] as? String,
            landscape: (data["landscape"] as? String).flatMap { JourneyLandscape(rawValue: $0.lowercased()) },
            catalogRevision: (data["catalog_revision"] as? Int) ?? 1,
            communicativeGoal: (data["communicative_goal"] as? String) ?? (data["description"] as? String) ?? "",
            guidePersonaId: data["guide_persona_id"] as? String,
            handoffPersonaId: data["handoff_persona_id"] as? String,
            requiredSenseIds: (data["required_sense_ids"] as? [String]) ?? [],
            supportingSenseIds: (data["supporting_sense_ids"] as? [String]) ?? [],
            legacyLessonIds: (data["legacy_lesson_ids"] as? [String]) ?? []
        )
    }
}

nonisolated enum ChallengeType: String, Sendable {
    case exposure = "exposure"
    case multipleChoice = "multiple_choice"
    case reply = "reply"
    case freeReply = "free_reply"
    case ordering = "ordering"
    case matchingCards = "matching_cards"

    init(raw: String?) {
        switch raw {
        case "exposure": self = .exposure
        case "multiple_choice", "multiple_options": self = .multipleChoice
        case "reply": self = .reply
        case "free_reply": self = .freeReply
        case "ordering": self = .ordering
        case "matching_cards": self = .matchingCards
        default: self = .multipleChoice
        }
    }
}

/// Pedagogical role of a challenge so mastery separates exposure, supported attempts,
/// unaided comprehension, and unaided production.
nonisolated enum ChallengeSkill: String, Codable, Hashable, Sendable {
    case exposure
    case supportedPractice = "supported_practice"
    case unaidedComprehension = "unaided_comprehension"
    case unaidedProduction = "unaided_production"
    case delayedRecall = "delayed_recall"

    var evidenceSkill: LearningEvidenceSkill {
        switch self {
        case .exposure: .exposure
        case .supportedPractice: .supportedAttempt
        case .unaidedComprehension: .unaidedComprehension
        case .unaidedProduction: .unaidedProduction
        case .delayedRecall: .delayedRecall
        }
    }
}

nonisolated struct ExposureCard: Hashable, Identifiable, Sendable {
    var id: String { senseId }
    let senseId: String
    let speakerPersonaId: String
    let phrase: String
    let glossIndonesian: String
    let contextNote: String
    let registerBadge: String?
}

nonisolated struct ReplyPrompt: Hashable, Sendable {
    let senseId: String
    let speakerPersonaId: String
    let settingLabel: String
    let partnerLine: String
    let partnerTranslation: String?
    let hint: String
    let exampleReply: String
    let acceptedReplies: [String]
    let fallbackExplanation: String
    let accessibleChoices: [String]
}

nonisolated struct ChallengeOption: Hashable, Identifiable, Sendable {
    var id: String { text }
    let text: String
    let correct: Bool
}

nonisolated struct MatchingCard: Hashable, Identifiable, Sendable {
    var id: String { "\(jawa)|\(indonesia)" }
    let jawa: String
    let indonesia: String
    let senseId: String?

    init(jawa: String, indonesia: String, senseId: String? = nil) {
        self.jawa = jawa
        self.indonesia = indonesia
        self.senseId = senseId
    }
}

nonisolated enum ChallengePayload: Hashable, Sendable {
    case exposure(cards: [ExposureCard])
    case reply(CafeLesson.Reply)
    case freeReply(ReplyPrompt)
    case multipleChoice(options: [ChallengeOption])
    case ordering(wordBank: [String], correctAnswers: [String])
    case matchingCards(cards: [MatchingCard])
}

nonisolated struct Challenge: Identifiable, Hashable, Sendable {
    let id: String
    let order: Int
    let question: String
    let instruction: String
    let type: ChallengeType
    let wordToLearn: String?
    let payload: ChallengePayload
    var scene: CafeLesson.Scene? = nil
    var assessedSenseIds: [String] = []
    var supportingSenseIds: [String] = []
    var skill: ChallengeSkill = .supportedPractice
    var contextId: String = ""
    var speakerPersonaId: String? = nil
    var dialogueLine: String? = nil
    var dialogueTranslation: String? = nil
    var hasRevealingVisualCue: Bool = false
    var hint: String? = nil

    var effectiveContextId: String {
        contextId.isEmpty ? id : contextId
    }

    /// All sense IDs linked to this challenge (explicit assessedSenseIds, matching cards,
    /// exposure cards, freeReply, or unambiguous legacy wordToLearn).
    var resolvedAssessedSenseIds: [String] {
        var ids = assessedSenseIds
        switch payload {
        case .exposure(let cards):
            for card in cards where !ids.contains(card.senseId) { ids.append(card.senseId) }
        case .freeReply(let prompt):
            if !ids.contains(prompt.senseId) { ids.append(prompt.senseId) }
        case .matchingCards(let cards):
            for card in cards {
                if let senseId = card.senseId, !ids.contains(senseId) { ids.append(senseId) }
            }
        case .reply, .multipleChoice, .ordering:
            break
        }
        if ids.isEmpty, let word = wordToLearn, let sense = VocabularyCatalog.sense(matchingLegacyWord: word) {
            ids.append(sense.id)
        }
        return ids
    }

    static func decode(lessonLogicalId: String, data: [String: Any]) -> Challenge? {
        let order = (data["order"] as? Int) ?? 0
        let id = "\(lessonLogicalId)-\(order)"
        let type = ChallengeType(raw: data["type"] as? String)
        let question = (data["question"] as? String) ?? ""
        let instruction = (data["instruction"] as? String) ?? ""
        let wordToLearn = data["word_to_learn"] as? String
        let assessedSenseIds = (data["assessed_sense_ids"] as? [String]) ?? []
        let supportingSenseIds = (data["supporting_sense_ids"] as? [String]) ?? []
        let contextId = (data["context_id"] as? String) ?? id
        let speakerPersonaId = data["speaker_persona_id"] as? String
        let dialogueLine = data["dialogue_line"] as? String
        let dialogueTranslation = data["dialogue_translation"] as? String
        let hasRevealingVisualCue = (data["has_revealing_visual_cue"] as? Bool) ?? false
        let hint = data["hint"] as? String

        let payload: ChallengePayload
        let scene = (data["scene"] as? String).flatMap(CafeLesson.Scene.init(rawValue:))
        var defaultSkill: ChallengeSkill = .supportedPractice

        switch type {
        case .exposure:
            let raw = (data["cards"] as? [[String: Any]]) ?? []
            let cards = raw.compactMap { d -> ExposureCard? in
                guard let senseId = d["sense_id"] as? String,
                      let phrase = d["phrase"] as? String,
                      let gloss = d["gloss"] as? String else { return nil }
                return ExposureCard(
                    senseId: senseId,
                    speakerPersonaId: (d["speaker_persona_id"] as? String) ?? speakerPersonaId ?? "char_wulan",
                    phrase: phrase,
                    glossIndonesian: gloss,
                    contextNote: (d["context_note"] as? String) ?? "",
                    registerBadge: d["register_badge"] as? String
                )
            }
            guard !cards.isEmpty else { return nil }
            payload = .exposure(cards: cards)
            defaultSkill = .exposure

        case .reply:
            guard scene == .bima, let expected = data["expected_reply"] as? String,
                  let answer = CafeLesson.Reply(rawValue: expected) else { return nil }
            payload = .reply(answer)
            defaultSkill = .unaidedProduction

        case .freeReply:
            guard let senseId = data["sense_id"] as? String,
                  let partnerLine = data["partner_line"] as? String,
                  let exampleReply = data["example_reply"] as? String,
                  let accepted = data["accepted_replies"] as? [String], !accepted.isEmpty else { return nil }
            payload = .freeReply(ReplyPrompt(
                senseId: senseId,
                speakerPersonaId: speakerPersonaId ?? "char_wulan",
                settingLabel: (data["setting_label"] as? String) ?? "",
                partnerLine: partnerLine,
                partnerTranslation: dialogueTranslation,
                hint: hint ?? "",
                exampleReply: exampleReply,
                acceptedReplies: accepted,
                fallbackExplanation: (data["fallback_explanation"] as? String) ?? "",
                accessibleChoices: (data["accessible_choices"] as? [String]) ?? []
            ))
            defaultSkill = .unaidedProduction

        case .multipleChoice:
            let raw = (data["options"] as? [[String: Any]]) ?? []
            let opts = raw.compactMap { d -> ChallengeOption? in
                guard let text = d["text"] as? String else { return nil }
                return ChallengeOption(text: text, correct: (d["correct"] as? Bool) ?? false)
            }
            payload = .multipleChoice(options: opts)
            defaultSkill = (scene == .already || scene == .notYet || hasRevealingVisualCue) ? .supportedPractice : .unaidedComprehension

        case .ordering:
            let bank = (data["word_bank"] as? [String]) ?? []
            let correct = (data["correct_answers"] as? [String]) ?? []
            payload = .ordering(wordBank: bank, correctAnswers: correct)
            defaultSkill = .supportedPractice

        case .matchingCards:
            let raw = (data["cards"] as? [[String: Any]]) ?? []
            let cards = raw.compactMap { d -> MatchingCard? in
                guard let jawa = d["jawa"] as? String, let indo = d["indonesia"] as? String else { return nil }
                return MatchingCard(jawa: jawa, indonesia: indo, senseId: d["sense_id"] as? String)
            }
            payload = .matchingCards(cards: cards)
            defaultSkill = .supportedPractice
        }

        let skill = (data["skill"] as? String).flatMap(ChallengeSkill.init(rawValue:)) ?? defaultSkill

        return Challenge(
            id: id,
            order: order,
            question: question,
            instruction: instruction,
            type: type,
            wordToLearn: wordToLearn,
            payload: payload,
            scene: scene,
            assessedSenseIds: assessedSenseIds,
            supportingSenseIds: supportingSenseIds,
            skill: skill,
            contextId: contextId,
            speakerPersonaId: speakerPersonaId,
            dialogueLine: dialogueLine,
            dialogueTranslation: dialogueTranslation,
            hasRevealingVisualCue: hasRevealingVisualCue || scene == .already || scene == .notYet,
            hint: hint
        )
    }
}

nonisolated struct Lesson: Identifiable, Hashable, Sendable {
    let id: String
    let order: Int
    let title: String
    let newChallengeCount: Int
    let srsChallengeCount: Int
    let challenges: [Challenge]
    var communicativeGoal: String = ""
    var speakerPersonaId: String? = nil
    var isHandoffStop: Bool = false

    /// All vocabulary sense IDs taught or practiced in this lesson.
    var taughtSenseIds: [String] {
        var seen = Set<String>()
        var result: [String] = []
        for challenge in challenges {
            for sid in challenge.resolvedAssessedSenseIds where seen.insert(sid).inserted {
                result.append(sid)
            }
        }
        return result
    }

    static func decode(
        documentId: String,
        sectionOrder: Int,
        unitOrder: Int,
        data: [String: Any]
    ) -> Lesson {
        let order = (data["order"] as? Int) ?? 0
        let logical = "\(sectionOrder)/\(unitOrder)/\(order)"
        let rawChallenges = (data["challenges"] as? [[String: Any]]) ?? []
        let challenges = rawChallenges
            .compactMap { Challenge.decode(lessonLogicalId: logical, data: $0) }
            .sorted { $0.order < $1.order }
        return Lesson(
            id: documentId,
            order: order,
            title: (data["title"] as? String) ?? "Pelajaran",
            newChallengeCount: (data["new_challenge_count"] as? Int) ?? challenges.count,
            srsChallengeCount: (data["srs_challenge_count"] as? Int) ?? 0,
            challenges: challenges,
            communicativeGoal: (data["communicative_goal"] as? String) ?? "",
            speakerPersonaId: data["speaker_persona_id"] as? String,
            isHandoffStop: (data["is_handoff_stop"] as? Bool) ?? false
        )
    }
}

// MARK: - Authored Challenge Builders for Coherent 5-Unit Starter Curriculum

nonisolated enum OfflineStarterCurriculum {
    static let sections: [LearningSection] = [
        LearningSection(
            id: "offline_sec_1",
            order: 1,
            title: "Sapaan & Keseharian",
            description: "Kenalan karo kosakata Ngoko Arekan lan sopan santun dhasar bendina.",
            backgroundImagePath: "peta_bagian_1"
        ),
        LearningSection(
            id: "offline_sec_2",
            order: 2,
            title: "Kuliner & Nongkrong",
            description: "Pesen panganan nang warung, ngopi, lan ngobrol santai bareng konco.",
            backgroundImagePath: "peta_bagian_2"
        ),
        LearningSection(
            id: "offline_sec_3",
            order: 3,
            title: "Mlaku-Mlaku",
            description: "Saka gunung tekan segara, ayo dolan bareng!",
            backgroundImagePath: nil
        ),
    ]

    static func units(for sectionId: String) -> [LearningUnit] {
        switch sectionId {
        case "offline_sec_1":
            return [
                LearningUnit(
                    id: "offline_unit_1_1",
                    order: 1,
                    title: "Ketemu Kanca",
                    description: "Menyapa teman, bercerita kabar, menanyakan makan/minum, dan memesan sederhana.",
                    reviewLessonId: "offline_lesson_1_1_5",
                    landscape: .village,
                    catalogRevision: 1,
                    communicativeGoal: "Menyapa teman, menjawab kabar, menanyakan makan/minum, dan memesan minuman sederhana.",
                    guidePersonaId: "char_wulan",
                    handoffPersonaId: "char_bima",
                    requiredSenseIds: VocabularyCatalog.unit1Core.map(\.id),
                    supportingSenseIds: ["ar.word.piye"],
                    legacyLessonIds: ["offline_lesson_1_1_1", "offline_lesson_1_1_2"]
                ),
                LearningUnit(
                    id: "offline_unit_1_2",
                    order: 2,
                    title: "Anggota Kulawarga",
                    description: "Mengenalkan keluarga, rumah, dan sapaan akrab khas Surabaya bersama Bima.",
                    reviewLessonId: "offline_lesson_1_2_3",
                    landscape: .city,
                    catalogRevision: 1,
                    communicativeGoal: "Mengenalkan anggota keluarga, teman, rumah, serta menyapa dengan Mas, Cak, dan Ning.",
                    guidePersonaId: "char_bima",
                    handoffPersonaId: "char_hendra_k",
                    requiredSenseIds: VocabularyCatalog.unit2Core.map(\.id),
                    supportingSenseIds: ["ar.noun.dulur", "ar.noun.mbak"],
                    legacyLessonIds: ["offline_lesson_1_2_1"]
                ),
            ]
        case "offline_sec_2":
            return [
                LearningUnit(
                    id: "offline_unit_2_1",
                    order: 1,
                    title: "Nang Warung Kopi",
                    description: "Memesan kopi, menjelaskan rasa makanan, dan berterima kasih di warung Cak Rudi.",
                    reviewLessonId: "offline_lesson_2_1_3",
                    landscape: .river,
                    catalogRevision: 1,
                    communicativeGoal: "Memesan kopi dan makanan di warung, menjelaskan rasa, dan mengucapkan terima kasih dengan sopan.",
                    guidePersonaId: "char_hendra_k",
                    handoffPersonaId: "char_sinta",
                    requiredSenseIds: VocabularyCatalog.unit3Core.map(\.id),
                    supportingSenseIds: ["ar.verb.pesen", "ar.num.siji", "ar.phrase.gak_usah_legi"],
                    legacyLessonIds: ["offline_lesson_2_1_1"]
                ),
            ]
        case "offline_sec_3":
            return [
                LearningUnit(
                    id: "offline_unit_3_1",
                    order: 1,
                    title: "Nang Gunung",
                    description: "Bercerita soal naik kereta, waktu dalam sehari, dan udara sejuk bersama Sinta.",
                    reviewLessonId: "offline_lesson_3_1_3",
                    landscape: .mountain,
                    catalogRevision: 1,
                    communicativeGoal: "Menceritakan perjalanan naik kereta ke gunung, menyebutkan waktu, dan berpamitan pulang.",
                    guidePersonaId: "char_sinta",
                    handoffPersonaId: "char_wulan",
                    requiredSenseIds: VocabularyCatalog.unit4Core.map(\.id),
                    supportingSenseIds: ["ar.noun.hawa", "ar.noun.sore", "ar.verb.arep"],
                    legacyLessonIds: ["offline_lesson_3_1_1"]
                ),
                LearningUnit(
                    id: "offline_unit_3_2",
                    order: 2,
                    title: "Dolan nang Pantai",
                    description: "Mengajak teman jalan-jalan ke pantai dan menikmati suasana laut bersama Wulan.",
                    reviewLessonId: "offline_lesson_3_2_3",
                    landscape: .beach,
                    catalogRevision: 1,
                    communicativeGoal: "Mengajak teman jalan-jalan ke pantai, mengenali suasana laut, dan merespons ajakan.",
                    guidePersonaId: "char_wulan",
                    handoffPersonaId: "char_bima",
                    requiredSenseIds: VocabularyCatalog.unit5Core.map(\.id),
                    supportingSenseIds: ["ar.interj.ayo", "ar.noun.ombak"],
                    legacyLessonIds: ["offline_lesson_3_2_1"]
                ),
            ]
        default:
            return []
        }
    }

    static func lessons(for unitId: String) -> [Lesson] {
        switch unitId {
        case "offline_unit_1_1":
            return unit1Lessons
        case "offline_unit_1_2":
            return unit2Lessons
        case "offline_unit_2_1":
            return unit3Lessons
        case "offline_unit_3_1":
            return unit4Lessons
        case "offline_unit_3_2":
            return unit5Lessons
        default:
            return []
        }
    }

    // MARK: - Helper Builders

    private static func exposureChallenge(
        id: String,
        order: Int,
        speaker: String,
        instruction: String,
        question: String,
        senseIds: [String]
    ) -> Challenge {
        let cards = senseIds.compactMap { sid -> ExposureCard? in
            guard let sense = VocabularyCatalog.sense(for: sid) else { return nil }
            return ExposureCard(
                senseId: sense.id,
                speakerPersonaId: speaker,
                phrase: sense.form,
                glossIndonesian: sense.glossIndonesian,
                contextNote: sense.contextNote,
                registerBadge: sense.register == .ngoko ? nil : sense.register.badge
            )
        }
        return Challenge(
            id: id,
            order: order,
            question: question,
            instruction: instruction,
            type: .exposure,
            wordToLearn: cards.first.flatMap { VocabularyCatalog.sense(for: $0.senseId)?.dictionaryWord },
            payload: .exposure(cards: cards),
            assessedSenseIds: senseIds,
            skill: .exposure,
            contextId: "exp_\(id)",
            speakerPersonaId: speaker,
            hasRevealingVisualCue: true
        )
    }

    private static func comprehensionCheck(
        id: String,
        order: Int,
        senseId: String,
        contextId: String,
        speaker: String,
        setting: String,
        line: String,
        question: String,
        options: [(String, Bool)],
        hint: String? = nil
    ) -> Challenge {
        let sense = VocabularyCatalog.sense(for: senseId)
        return Challenge(
            id: id,
            order: order,
            question: question,
            instruction: setting,
            type: .multipleChoice,
            wordToLearn: sense?.dictionaryWord,
            payload: .multipleChoice(options: options.map { ChallengeOption(text: $0.0, correct: $0.1) }),
            assessedSenseIds: [senseId],
            skill: .unaidedComprehension,
            contextId: contextId,
            speakerPersonaId: speaker,
            dialogueLine: line,
            dialogueTranslation: nil, // No translation during unaided comprehension check!
            hasRevealingVisualCue: false,
            hint: hint
        )
    }

    private static func productionCheck(
        id: String,
        order: Int,
        senseId: String,
        contextId: String,
        speaker: String,
        setting: String,
        partnerLine: String,
        goalQuestion: String,
        hint: String,
        exampleReply: String,
        acceptedReplies: [String],
        accessibleChoices: [String]
    ) -> Challenge {
        let sense = VocabularyCatalog.sense(for: senseId)
        return Challenge(
            id: id,
            order: order,
            question: goalQuestion,
            instruction: setting,
            type: .freeReply,
            wordToLearn: sense?.dictionaryWord,
            payload: .freeReply(ReplyPrompt(
                senseId: senseId,
                speakerPersonaId: speaker,
                settingLabel: setting,
                partnerLine: partnerLine,
                partnerTranslation: nil, // No translation during unaided production check!
                hint: hint,
                exampleReply: exampleReply,
                acceptedReplies: acceptedReplies,
                fallbackExplanation: sense?.practiceCard?.fallbackExplanation ?? "“\(exampleReply)” berarti “\(sense?.glossIndonesian ?? "")”.",
                accessibleChoices: accessibleChoices
            )),
            assessedSenseIds: [senseId],
            skill: .unaidedProduction,
            contextId: contextId,
            speakerPersonaId: speaker,
            dialogueLine: partnerLine,
            dialogueTranslation: nil,
            hasRevealingVisualCue: false,
            hint: hint
        )
    }

    private static func matchingPractice(
        id: String,
        order: Int,
        question: String,
        instruction: String,
        senseIds: [String]
    ) -> Challenge {
        let cards = senseIds.compactMap { sid -> MatchingCard? in
            guard let sense = VocabularyCatalog.sense(for: sid) else { return nil }
            return MatchingCard(jawa: sense.form, indonesia: sense.glossIndonesian, senseId: sense.id)
        }
        return Challenge(
            id: id,
            order: order,
            question: question,
            instruction: instruction,
            type: .matchingCards,
            wordToLearn: senseIds.first.flatMap { VocabularyCatalog.sense(for: $0)?.dictionaryWord },
            payload: .matchingCards(cards: cards),
            assessedSenseIds: senseIds,
            skill: .supportedPractice,
            contextId: "match_\(id)",
            hasRevealingVisualCue: false
        )
    }

    // MARK: - Unit 1: Ketemu Kanca (5 lessons here + CafeLesson inserted at index 1 = 6 stops!)
    // Stop 1: offline_lesson_1_1_1 (Meet Wulan: Piye kabare?, apik, awakmu)
    // Stop 2: adibasa_cafe_01 (Animated café with Wulan & Bima: wis, durung, ngombe) — inserted by includingCafe()
    // Stop 3: offline_lesson_1_1_2 (Feelings: aku, kesel, luwe + fresh recall of Stop 1)
    // Stop 4: offline_lesson_1_1_3 (Wis mangan?: mangan + fresh unaided checks for wis, durung, luwe, kesel, aku)
    // Stop 5: offline_lesson_1_1_4 (Offer & order: banyu, gelem, pesen, siji, gak usah legi + fresh ngombe)
    // Stop 6: offline_lesson_1_1_5 (Handoff with Bima at warung: fresh production/comprehension transfer)

    private static var unit1Lessons: [Lesson] {
        [
            Lesson(
                id: "offline_lesson_1_1_1",
                order: 1,
                title: "Sapaan & Kabar",
                newChallengeCount: 6,
                srsChallengeCount: 0,
                challenges: [
                    exposureChallenge(
                        id: "1/1/1-1",
                        order: 1,
                        speaker: "char_wulan",
                        instruction: "Kenalan dulu bersama Wulan",
                        question: "Wulan menyapamu saat baru bertemu.",
                        senseIds: ["ar.greeting.piye_kabare", "ar.adj.apik", "ar.pron.awakmu"]
                    ),
                    comprehensionCheck(
                        id: "1/1/1-2",
                        order: 2,
                        senseId: "ar.greeting.piye_kabare",
                        contextId: "u1_s1_comp_piye_kabare",
                        speaker: "char_wulan",
                        setting: "Wulan menyapamu di teras",
                        line: "Piye kabare?",
                        question: "Apa arti sapaan Wulan?",
                        options: [
                            ("Apa kabar?", true),
                            ("Mau pulang sekarang?", false),
                            ("Sudah makan?", false),
                        ],
                        hint: "Sapaan pembuka saat bertemu teman."
                    ),
                    comprehensionCheck(
                        id: "1/1/1-3",
                        order: 3,
                        senseId: "ar.adj.apik",
                        contextId: "u1_s1_comp_apik",
                        speaker: "char_wulan",
                        setting: "Kamu menyapa Wulan lebih dulu",
                        line: "Apik.",
                        question: "Bagaimana kabar Wulan?",
                        options: [
                            ("Baik", true),
                            ("Lapar", false),
                            ("Belum minum", false),
                        ]
                    ),
                    comprehensionCheck(
                        id: "1/1/1-4",
                        order: 4,
                        senseId: "ar.pron.awakmu",
                        contextId: "u1_s1_comp_awakmu",
                        speaker: "char_wulan",
                        setting: "Wulan membalas sapaanmu",
                        line: "Apik. Awakmu?",
                        question: "Apa arti kata kedua yang diucapkan Wulan?",
                        options: [
                            ("Kamu?", true),
                            ("Saya", false),
                            ("Teman", false),
                        ]
                    ),
                    productionCheck(
                        id: "1/1/1-5",
                        order: 5,
                        senseId: "ar.adj.apik",
                        contextId: "u1_s1_prod_apik",
                        speaker: "char_wulan",
                        setting: "Giliranmu menjawab Wulan",
                        partnerLine: "Piye kabare?",
                        goalQuestion: "Jawab dalam bahasa Jawa bahwa kabarmu baik.",
                        hint: "Satu kata untuk “baik”.",
                        exampleReply: "Apik.",
                        acceptedReplies: ["Apik", "Apik.", "Apik rek", "Kabarku apik", "Apik awakmu", "Apik, awakmu?"],
                        accessibleChoices: ["Apik.", "Piye kabare?", "Awakmu?"]
                    ),
                    productionCheck(
                        id: "1/1/1-6",
                        order: 6,
                        senseId: "ar.greeting.piye_kabare",
                        contextId: "u1_s1_prod_piye_kabare",
                        speaker: "char_bima",
                        setting: "Bima lewat dan melambai kepadamu",
                        partnerLine: "Halo, Rek!",
                        goalQuestion: "Tanyakan kabar Bima dalam bahasa Jawa.",
                        hint: "Gunakan ungkapan untuk “Apa kabar?”.",
                        exampleReply: "Piye kabare?",
                        acceptedReplies: ["Piye kabare?", "Piye kabare", "Piye kabare rek", "Piye kabarmu?", "Piye kabarmu"],
                        accessibleChoices: ["Piye kabare?", "Apik.", "Awakmu?"]
                    ),
                ],
                communicativeGoal: "Menyapa teman, menjawab kabar, dan menanyakan kabar balik.",
                speakerPersonaId: "char_wulan"
            ),
            // Order 2 is CafeLesson.lesson ("adibasa_cafe_01") inserted by LearningCourse.includingCafe()!
            Lesson(
                id: "offline_lesson_1_1_2",
                order: 3,
                title: "Kabar & Rasa Lapar",
                newChallengeCount: 7,
                srsChallengeCount: 1,
                challenges: [
                    exposureChallenge(
                        id: "1/1/2-1",
                        order: 1,
                        speaker: "char_wulan",
                        instruction: "Ungkapkan keadaanmu hari ini",
                        question: "Wulan mengenalkan cara bercerita saat capek atau lapar.",
                        senseIds: ["ar.pron.aku", "ar.adj.kesel", "ar.adj.luwe"]
                    ),
                    comprehensionCheck(
                        id: "1/1/2-2",
                        order: 2,
                        senseId: "ar.pron.aku",
                        contextId: "u1_s3_comp_aku",
                        speaker: "char_wulan",
                        setting: "Wulan bercerita setelah mengajar",
                        line: "Aku apik.",
                        question: "Siapa yang dimaksud dengan kata pertama Wulan?",
                        options: [
                            ("Diri Wulan sendiri (saya)", true),
                            ("Kamu", false),
                            ("Bima", false),
                        ]
                    ),
                    comprehensionCheck(
                        id: "1/1/2-3",
                        order: 3,
                        senseId: "ar.adj.kesel",
                        contextId: "u1_s3_comp_kesel",
                        speaker: "char_wulan",
                        setting: "Sore hari setelah berjalan jauh",
                        line: "Aku kesel.",
                        question: "Apa yang dirasakan Wulan?",
                        options: [
                            ("Capek / lelah", true),
                            ("Lapar", false),
                            ("Sudah minum", false),
                        ]
                    ),
                    comprehensionCheck(
                        id: "1/1/2-4",
                        order: 4,
                        senseId: "ar.adj.luwe",
                        contextId: "u1_s3_comp_luwe",
                        speaker: "char_bima",
                        setting: "Menjelang siang bersama Bima",
                        line: "Aku luwe.",
                        question: "Bagaimana keadaan Bima?",
                        options: [
                            ("Lapar", true),
                            ("Capek", false),
                            ("Baik-baik saja", false),
                        ]
                    ),
                    matchingPractice(
                        id: "1/1/2-5",
                        order: 5,
                        question: "Pasangkan ungkapan dengan artinya",
                        instruction: "Latihan mengingat kosakata yang sudah dikenalkan.",
                        senseIds: ["ar.pron.aku", "ar.adj.kesel", "ar.adj.luwe", "ar.pron.awakmu"]
                    ),
                    productionCheck(
                        id: "1/1/2-6",
                        order: 6,
                        senseId: "ar.pron.awakmu",
                        contextId: "u1_s3_prod_awakmu",
                        speaker: "char_bima",
                        setting: "Bima menyapamu di jalan",
                        partnerLine: "Piye kabare?",
                        goalQuestion: "Setelah menjawab “Apik”, tanyakan balik “Kamu?” dalam bahasa Jawa.",
                        hint: "Kata ganti “kamu” yang akrab.",
                        exampleReply: "Awakmu?",
                        acceptedReplies: ["Awakmu?", "Awakmu", "Apik awakmu", "Apik, awakmu?", "Apik. Awakmu?"],
                        accessibleChoices: ["Awakmu?", "Aku kesel.", "Aku luwe."]
                    ),
                    productionCheck(
                        id: "1/1/2-7",
                        order: 7,
                        senseId: "ar.adj.kesel",
                        contextId: "u1_s3_prod_kesel",
                        speaker: "char_bima",
                        setting: "Setelah jalan kaki bersama Bima",
                        partnerLine: "Awakmu piye saiki?",
                        goalQuestion: "Katakan dalam bahasa Jawa bahwa kamu capek.",
                        hint: "Gunakan kata untuk “capek”.",
                        exampleReply: "Aku kesel.",
                        acceptedReplies: ["Kesel", "Kesel.", "Aku kesel", "Aku kesel.", "Kesel pol"],
                        accessibleChoices: ["Aku kesel.", "Aku luwe.", "Apik."]
                    ),
                ],
                communicativeGoal: "Mengungkapkan keadaan diri (capek, lapar) dan menanyakan kabar balik.",
                speakerPersonaId: "char_wulan"
            ),
            Lesson(
                id: "offline_lesson_1_1_3",
                order: 4,
                title: "Wis Mangan?",
                newChallengeCount: 7,
                srsChallengeCount: 2,
                challenges: [
                    exposureChallenge(
                        id: "1/1/3-1",
                        order: 1,
                        speaker: "char_wulan",
                        instruction: "Menanyakan apakah teman sudah makan",
                        question: "Wulan memadukan “mangan” dengan “wis” dan “durung”.",
                        senseIds: ["ar.verb.mangan", "ar.adv.wis", "ar.adv.durung"]
                    ),
                    comprehensionCheck(
                        id: "1/1/3-2",
                        order: 2,
                        senseId: "ar.verb.mangan",
                        contextId: "u1_s4_comp_mangan",
                        speaker: "char_wulan",
                        setting: "Wulan bertanya di ruang istirahat",
                        line: "Awakmu wis mangan?",
                        question: "Apa yang ditanyakan Wulan?",
                        options: [
                            ("Apakah kamu sudah makan?", true),
                            ("Apakah kamu sudah minum?", false),
                            ("Apakah kamu capek?", false),
                        ]
                    ),
                    // Unaided comprehension for `wis` WITHOUT any revealing drink glass!
                    comprehensionCheck(
                        id: "1/1/3-3",
                        order: 3,
                        senseId: "ar.adv.wis",
                        contextId: "u1_s4_comp_wis",
                        speaker: "char_wulan",
                        setting: "Tanpa petunjuk gambar · Kamu bertanya “Wis mangan?”",
                        line: "Wis.",
                        question: "Apa maksud jawaban Wulan?",
                        options: [
                            ("Sudah makan", true),
                            ("Belum makan", false),
                            ("Lapar sekali", false),
                        ]
                    ),
                    // Unaided comprehension for `durung` WITHOUT any revealing drink glass!
                    comprehensionCheck(
                        id: "1/1/3-4",
                        order: 4,
                        senseId: "ar.adv.durung",
                        contextId: "u1_s4_comp_durung",
                        speaker: "char_wulan",
                        setting: "Tanpa petunjuk gambar · Kamu bertanya “Wis mangan?”",
                        line: "Durung.",
                        question: "Apa maksud jawaban Wulan kali ini?",
                        options: [
                            ("Belum makan", true),
                            ("Sudah makan", false),
                            ("Sudah kenyang", false),
                        ]
                    ),
                    productionCheck(
                        id: "1/1/3-5",
                        order: 5,
                        senseId: "ar.pron.aku",
                        contextId: "u1_s4_prod_aku",
                        speaker: "char_wulan",
                        setting: "Wulan bertanya sebelum memesan makanan",
                        partnerLine: "Sapa sing durung mangan?",
                        goalQuestion: "Jawab dalam bahasa Jawa: “Saya” (atau “Saya belum”).",
                        hint: "Mulai dengan kata ganti “saya”.",
                        exampleReply: "Aku.",
                        acceptedReplies: ["Aku", "Aku.", "Aku durung", "Aku durung mangan"],
                        accessibleChoices: ["Aku.", "Awakmu.", "Wis."]
                    ),
                    productionCheck(
                        id: "1/1/3-6",
                        order: 6,
                        senseId: "ar.adj.luwe",
                        contextId: "u1_s4_prod_luwe",
                        speaker: "char_wulan",
                        setting: "Wulan menanyakan keadaanmu menjelang siang",
                        partnerLine: "Awakmu wis mangan?",
                        goalQuestion: "Katakan dalam bahasa Jawa bahwa kamu lapar.",
                        hint: "Kata untuk “lapar” dalam bahasa Jawa.",
                        exampleReply: "Aku luwe.",
                        acceptedReplies: ["Luwe", "Luwe.", "Aku luwe", "Aku luwe.", "Durung, aku luwe"],
                        accessibleChoices: ["Aku luwe.", "Aku kesel.", "Wis."]
                    ),
                    productionCheck(
                        id: "1/1/3-7",
                        order: 7,
                        senseId: "ar.adv.wis",
                        contextId: "u1_s4_prod_wis",
                        speaker: "char_bima",
                        setting: "Bima bertanya di siang hari",
                        partnerLine: "Awakmu wis mangan?",
                        goalQuestion: "Jawab dalam bahasa Jawa bahwa kamu sudah makan.",
                        hint: "Satu kata untuk “sudah”.",
                        exampleReply: "Wis.",
                        acceptedReplies: ["Wis", "Wis.", "Wes", "Wes.", "Aku wis", "Wis mangan", "Aku wis mangan"],
                        accessibleChoices: ["Wis.", "Durung.", "Luwe."]
                    ),
                ],
                communicativeGoal: "Menanyakan apakah teman sudah makan dan menjawab sudah atau belum tanpa bantuan gambar.",
                speakerPersonaId: "char_wulan"
            ),
            Lesson(
                id: "offline_lesson_1_1_4",
                order: 5,
                title: "Tawari Minum & Pesen",
                newChallengeCount: 10,
                srsChallengeCount: 1,
                challenges: [
                    exposureChallenge(
                        id: "1/1/4-1",
                        order: 1,
                        speaker: "char_wulan",
                        instruction: "Menawarkan minum dan memesan di warung",
                        question: "Wulan mengenalkan cara menawarkan air dan memesan minuman.",
                        senseIds: ["ar.noun.banyu", "ar.verb.gelem", "ar.verb.pesen", "ar.num.siji", "ar.phrase.gak_usah_legi"]
                    ),
                    // Fresh unaided comprehension for `ngombe` (distinct from Café visual scene)
                    comprehensionCheck(
                        id: "1/1/4-2",
                        order: 2,
                        senseId: "ar.verb.ngombe",
                        contextId: "u1_s5_comp_ngombe",
                        speaker: "char_wulan",
                        setting: "Setelah makan siang bersama Wulan",
                        line: "Awakmu wis ngombe?",
                        question: "Apa yang ditanyakan Wulan?",
                        options: [
                            ("Apakah kamu sudah minum?", true),
                            ("Apakah kamu mau pulang?", false),
                            ("Apakah kamu lapar?", false),
                        ]
                    ),
                    comprehensionCheck(
                        id: "1/1/4-3",
                        order: 3,
                        senseId: "ar.noun.banyu",
                        contextId: "u1_s5_comp_banyu",
                        speaker: "char_wulan",
                        setting: "Wulan menawarimu minuman di meja",
                        line: "Gelem banyu?",
                        question: "Minuman apa yang ditawarkan Wulan?",
                        options: [
                            ("Air", true),
                            ("Kopi manis", false),
                            ("Makanan", false),
                        ]
                    ),
                    comprehensionCheck(
                        id: "1/1/4-4",
                        order: 4,
                        senseId: "ar.verb.gelem",
                        contextId: "u1_s5_comp_gelem",
                        speaker: "char_wulan",
                        setting: "Kamu menawarkan air kepada Wulan",
                        line: "Gelem.",
                        question: "Apa maksud jawaban Wulan?",
                        options: [
                            ("Wulan mau", true),
                            ("Wulan belum mau", false),
                            ("Wulan sudah minum", false),
                        ]
                    ),
                    comprehensionCheck(
                        id: "1/1/4-5",
                        order: 5,
                        senseId: "ar.verb.pesen",
                        contextId: "u1_s5_comp_pesen",
                        speaker: "char_wulan",
                        setting: "Di meja warung bersama Wulan",
                        line: "Aku pesen banyu siji.",
                        question: "Apa yang dilakukan Wulan?",
                        options: [
                            ("Memesan satu air", true),
                            ("Menolak minum", false),
                            ("Menanyakan kabar", false),
                        ]
                    ),
                    comprehensionCheck(
                        id: "1/1/4-6",
                        order: 6,
                        senseId: "ar.num.siji",
                        contextId: "u1_s5_comp_siji",
                        speaker: "char_wulan",
                        setting: "Wulan menyebutkan jumlah pesanannya",
                        line: "Banyu siji.",
                        question: "Berapa gelas air yang diminta Wulan?",
                        options: [
                            ("Satu", true),
                            ("Dua", false),
                            ("Tiga", false),
                        ]
                    ),
                    comprehensionCheck(
                        id: "1/1/4-7",
                        order: 7,
                        senseId: "ar.phrase.gak_usah_legi",
                        contextId: "u1_s5_comp_gak_usah_legi",
                        speaker: "char_wulan",
                        setting: "Wulan memberi catatan untuk minumannya",
                        line: "Pesen siji, gak usah legi.",
                        question: "Catatan apa yang diberikan Wulan?",
                        options: [
                            ("Tidak usah manis", true),
                            ("Buat sangat manis", false),
                            ("Tambah satu lagi", false),
                        ]
                    ),
                    productionCheck(
                        id: "1/1/4-8",
                        order: 8,
                        senseId: "ar.verb.mangan",
                        contextId: "u1_s5_prod_mangan",
                        speaker: "char_wulan",
                        setting: "Wulan terlihat lapar setelah kelas selesai",
                        partnerLine: "Aku luwe banget.",
                        goalQuestion: "Tanyakan “Sudah makan?” dalam bahasa Jawa.",
                        hint: "Gabungkan “wis” dan kata untuk “makan”.",
                        exampleReply: "Wis mangan?",
                        acceptedReplies: ["Mangan", "Wis mangan?", "Wis mangan", "Awakmu wis mangan?", "Ayo mangan"],
                        accessibleChoices: ["Wis mangan?", "Wis ngombe?", "Gelem banyu?"]
                    ),
                    productionCheck(
                        id: "1/1/4-9",
                        order: 9,
                        senseId: "ar.verb.ngombe",
                        contextId: "u1_s5_prod_ngombe",
                        speaker: "char_wulan",
                        setting: "Wulan selesai berjalan jauh",
                        partnerLine: "Aku kesel pol.",
                        goalQuestion: "Tanyakan “Sudah minum?” dalam bahasa Jawa.",
                        hint: "Gabungkan “wis” dan kata untuk “minum”.",
                        exampleReply: "Wis ngombe?",
                        acceptedReplies: ["Ngombe", "Wis ngombe?", "Wis ngombe", "Awakmu wis ngombe?", "Gelem ngombe?"],
                        accessibleChoices: ["Wis ngombe?", "Wis mangan?", "Piye kabare?"]
                    ),
                    productionCheck(
                        id: "1/1/4-10",
                        order: 10,
                        senseId: "ar.verb.gelem",
                        contextId: "u1_s5_prod_gelem",
                        speaker: "char_wulan",
                        setting: "Wulan menawarimu minuman segar",
                        partnerLine: "Gelem banyu?",
                        goalQuestion: "Jawab dalam bahasa Jawa bahwa kamu mau.",
                        hint: "Satu kata untuk “mau”.",
                        exampleReply: "Gelem.",
                        acceptedReplies: ["Gelem", "Gelem.", "Aku gelem", "Gelem banyu", "Aku gelem banyu"],
                        accessibleChoices: ["Gelem.", "Durung.", "Kesel."]
                    ),
                ],
                communicativeGoal: "Menawarkan air, menerima tawaran, dan memesan minuman tanpa manis.",
                speakerPersonaId: "char_wulan"
            ),
            Lesson(
                id: "offline_lesson_1_1_5",
                order: 6,
                title: "Ketemu Bima di Warung",
                newChallengeCount: 5,
                srsChallengeCount: 5,
                challenges: [
                    productionCheck(
                        id: "1/1/5-1",
                        order: 1,
                        senseId: "ar.adv.durung",
                        contextId: "u1_s6_prod_durung",
                        speaker: "char_bima",
                        setting: "Bima menyapamu di warung",
                        partnerLine: "Wis mangan?",
                        goalQuestion: "Jawab dalam bahasa Jawa bahwa kamu belum makan. Satu kata saja cukup.",
                        hint: "Lawan kata dari “wis”.",
                        exampleReply: "Durung.",
                        acceptedReplies: ["Durung", "Durung.", "Aku durung", "Durung mangan", "Aku durung mangan"],
                        accessibleChoices: ["Durung.", "Wis.", "Gelem."]
                    ),
                    productionCheck(
                        id: "1/1/5-2",
                        order: 2,
                        senseId: "ar.noun.banyu",
                        contextId: "u1_s6_prod_banyu",
                        speaker: "char_bima",
                        setting: "Bima menanyakan minuman pilihanmu",
                        partnerLine: "Gelem ngombe opo?",
                        goalQuestion: "Katakan kamu mau “air” dalam bahasa Jawa.",
                        hint: "Kata untuk “air”.",
                        exampleReply: "Banyu.",
                        acceptedReplies: ["Banyu", "Banyu.", "Gelem banyu", "Pesen banyu", "Banyu siji", "Pesen banyu siji"],
                        accessibleChoices: ["Banyu.", "Mangan.", "Kesel."]
                    ),
                    productionCheck(
                        id: "1/1/5-3",
                        order: 3,
                        senseId: "ar.verb.pesen",
                        contextId: "u1_s6_prod_pesen",
                        speaker: "char_bima",
                        setting: "Bima membantumu memesan di warung",
                        partnerLine: "Ayo, langsung bilang mau pesan apa.",
                        goalQuestion: "Katakan “Pesan air satu” dalam bahasa Jawa.",
                        hint: "Mulai dengan kata kerja “pesen”.",
                        exampleReply: "Pesen banyu siji.",
                        acceptedReplies: ["Pesen", "Pesen.", "Pesen banyu", "Pesen siji", "Pesen banyu siji", "Aku pesen banyu siji"],
                        accessibleChoices: ["Pesen banyu siji.", "Wis ngombe.", "Aku luwe."]
                    ),
                    productionCheck(
                        id: "1/1/5-4",
                        order: 4,
                        senseId: "ar.num.siji",
                        contextId: "u1_s6_prod_siji",
                        speaker: "char_bima",
                        setting: "Bima memastikan jumlah pesananmu",
                        partnerLine: "Pesen banyu berapa gelas?",
                        goalQuestion: "Jawab “Satu” dalam bahasa Jawa.",
                        hint: "Kata bilangan untuk “satu”.",
                        exampleReply: "Siji.",
                        acceptedReplies: ["Siji", "Siji.", "Banyu siji", "Pesen siji", "Pesen banyu siji"],
                        accessibleChoices: ["Siji.", "Banyu.", "Gelem."]
                    ),
                    productionCheck(
                        id: "1/1/5-5",
                        order: 5,
                        senseId: "ar.phrase.gak_usah_legi",
                        contextId: "u1_s6_prod_gak_usah_legi",
                        speaker: "char_bima",
                        setting: "Bima hampir menambahkan gula ke minumanmu",
                        partnerLine: "Tehnya dibikin manis ya?",
                        goalQuestion: "Koreksi dalam bahasa Jawa: “Tidak usah manis.”",
                        hint: "Ungkapan tiga kata: “gak usah …”",
                        exampleReply: "Gak usah legi.",
                        acceptedReplies: ["Gak usah legi", "Gak usah legi.", "Ga usah legi", "Gak usah legi-legi", "Ga usah legi-legi"],
                        accessibleChoices: ["Gak usah legi.", "Pesen siji.", "Gelem banyu."]
                    ),
                ],
                communicativeGoal: "Menjalankan percakapan mandiri di warung bersama Bima sebelum masuk Unit 2.",
                speakerPersonaId: "char_bima",
                isHandoffStop: true
            ),
        ]
    }

    // MARK: - Unit 2: Anggota Kulawarga (Bima -> Cak Rudi, 3 stops, 9 core senses)

    private static var unit2Lessons: [Lesson] {
        [
            Lesson(
                id: "offline_lesson_1_2_1",
                order: 1,
                title: "Dulur & Kanca",
                newChallengeCount: 7,
                srsChallengeCount: 0,
                challenges: [
                    exposureChallenge(
                        id: "1/2/1-1",
                        order: 1,
                        speaker: "char_bima",
                        instruction: "Bima mengenalkan teman dan sapaan kakak/adik",
                        question: "Kenali panggilan akrab di Surabaya bersama Bima.",
                        senseIds: ["ar.noun.kanca", "ar.noun.adhi", "ar.noun.mas", "ar.noun.cak", "ar.noun.ning"]
                    ),
                    matchingPractice(
                        id: "1/2/1-2",
                        order: 2,
                        question: "Pasangkan sebutan keluarga dan teman",
                        instruction: "Pasangkan kata Jawa dengan artinya.",
                        senseIds: ["ar.noun.kanca", "ar.noun.adhi", "ar.noun.mas", "ar.noun.cak", "ar.noun.ning"]
                    ),
                    comprehensionCheck(
                        id: "1/2/1-3",
                        order: 3,
                        senseId: "ar.noun.kanca",
                        contextId: "u2_s1_comp_kanca",
                        speaker: "char_bima",
                        setting: "Bima mengenalkan Wulan kepadamu",
                        line: "Wulan iki kanca apik.",
                        question: "Siapa Wulan bagi Bima?",
                        options: [
                            ("Teman yang baik", true),
                            ("Adiknya", false),
                            ("Ibunya", false),
                        ]
                    ),
                    comprehensionCheck(
                        id: "1/2/1-4",
                        order: 4,
                        senseId: "ar.noun.adhi",
                        contextId: "u2_s1_comp_adhi",
                        speaker: "char_bima",
                        setting: "Bima bercerita tentang keluarganya",
                        line: "Adhi wis mangan.",
                        question: "Siapa yang sudah makan?",
                        options: [
                            ("Adik", true),
                            ("Kakak laki-laki", false),
                            ("Teman", false),
                        ]
                    ),
                    comprehensionCheck(
                        id: "1/2/1-5",
                        order: 5,
                        senseId: "ar.noun.mas",
                        contextId: "u2_s1_comp_mas",
                        speaker: "char_bima",
                        setting: "Bima menyapa seseorang di depan rumah",
                        line: "Mas, piye kabare?",
                        question: "Kepada siapa Bima bertanya kabar?",
                        options: [
                            ("Kakak laki-laki", true),
                            ("Kakak perempuan", false),
                            ("Adik", false),
                        ]
                    ),
                    comprehensionCheck(
                        id: "1/2/1-6",
                        order: 6,
                        senseId: "ar.noun.cak",
                        contextId: "u2_s1_comp_cak",
                        speaker: "char_bima",
                        setting: "Bima menyapa gaya Surabaya",
                        line: "Cak Rudi, wis mangan?",
                        question: "Apa arti sapaan “Cak”?",
                        options: [
                            ("Kakak laki-laki (khas Surabaya)", true),
                            ("Kakak perempuan (khas Surabaya)", false),
                            ("Ayah", false),
                        ]
                    ),
                    comprehensionCheck(
                        id: "1/2/1-7",
                        order: 7,
                        senseId: "ar.noun.ning",
                        contextId: "u2_s1_comp_ning",
                        speaker: "char_bima",
                        setting: "Bima menyapa kakak perempuan di Surabaya",
                        line: "Ning, gelem banyu?",
                        question: "Siapa yang disapa dengan sebutan “Ning”?",
                        options: [
                            ("Kakak perempuan (khas Surabaya)", true),
                            ("Kakak laki-laki", false),
                            ("Adik", false),
                        ]
                    ),
                ],
                communicativeGoal: "Mengenali sebutan teman, adik, dan sapaan Mas, Cak, serta Ning.",
                speakerPersonaId: "char_bima"
            ),
            Lesson(
                id: "offline_lesson_1_2_2",
                order: 2,
                title: "Bapak, Ibu & Omah",
                newChallengeCount: 8,
                srsChallengeCount: 2,
                challenges: [
                    exposureChallenge(
                        id: "1/2/2-1",
                        order: 1,
                        speaker: "char_bima",
                        instruction: "Bima menceritakan rumah dan orang tuanya",
                        question: "Kenali kata untuk orang tua dan tempat tinggal.",
                        senseIds: ["ar.noun.omah", "ar.noun.bapak", "ar.noun.ibu", "ar.adj.cedhak"]
                    ),
                    comprehensionCheck(
                        id: "1/2/2-2",
                        order: 2,
                        senseId: "ar.noun.omah",
                        contextId: "u2_s2_comp_omah",
                        speaker: "char_bima",
                        setting: "Bima bercerita tentang akhir pekan",
                        line: "Aku nang omah.",
                        question: "Di mana Bima berada?",
                        options: [
                            ("Di rumah", true),
                            ("Di warung", false),
                            ("Di gunung", false),
                        ]
                    ),
                    comprehensionCheck(
                        id: "1/2/2-3",
                        order: 3,
                        senseId: "ar.noun.bapak",
                        contextId: "u2_s2_comp_bapak",
                        speaker: "char_bima",
                        setting: "Bima menyebut anggota keluarganya",
                        line: "Bapak wis ngombe.",
                        question: "Siapa yang sudah minum?",
                        options: [
                            ("Ayah / Bapak", true),
                            ("Ibu", false),
                            ("Teman", false),
                        ]
                    ),
                    comprehensionCheck(
                        id: "1/2/2-4",
                        order: 4,
                        senseId: "ar.noun.ibu",
                        contextId: "u2_s2_comp_ibu",
                        speaker: "char_bima",
                        setting: "Bima menceritakan ibunya",
                        line: "Ibu nang omah.",
                        question: "Siapa yang sedang di rumah?",
                        options: [
                            ("Ibu", true),
                            ("Bapak", false),
                            ("Adik", false),
                        ]
                    ),
                    comprehensionCheck(
                        id: "1/2/2-5",
                        order: 5,
                        senseId: "ar.adj.cedhak",
                        contextId: "u2_s2_comp_cedhak",
                        speaker: "char_bima",
                        setting: "Bima menjelaskan lokasi rumahnya",
                        line: "Omahku cedhak pasar.",
                        question: "Bagaimana jarak rumah Bima dari pasar?",
                        options: [
                            ("Dekat", true),
                            ("Sangat jauh", false),
                            ("Belum tahu", false),
                        ]
                    ),
                    Challenge(
                        id: "1/2/2-6",
                        order: 6,
                        question: "Susun kalimat: “Rumahku dekat pasar”",
                        instruction: "Susun kata menjadi kalimat yang tepat.",
                        type: .ordering,
                        wordToLearn: "omah",
                        payload: .ordering(
                            wordBank: ["pasar", "Omahku", "cedhak"],
                            correctAnswers: ["Omahku", "cedhak", "pasar"]
                        ),
                        assessedSenseIds: ["ar.noun.omah", "ar.adj.cedhak"],
                        skill: .supportedPractice,
                        contextId: "u2_s2_ord_omah_cedhak",
                        speakerPersonaId: "char_bima"
                    ),
                    productionCheck(
                        id: "1/2/2-7",
                        order: 7,
                        senseId: "ar.noun.kanca",
                        contextId: "u2_s2_prod_kanca",
                        speaker: "char_bima",
                        setting: "Bima menanyakan hubunganmu dengan Wulan",
                        partnerLine: "Wulan iku sapa?",
                        goalQuestion: "Jawab dalam bahasa Jawa bahwa Wulan adalah “teman”.",
                        hint: "Kata untuk “teman”.",
                        exampleReply: "Kanca.",
                        acceptedReplies: ["Kanca", "Kanca.", "Konco", "Konco.", "Kancaku", "Koncoku"],
                        accessibleChoices: ["Kanca.", "Adhi.", "Omah."]
                    ),
                    productionCheck(
                        id: "1/2/2-8",
                        order: 8,
                        senseId: "ar.noun.adhi",
                        contextId: "u2_s2_prod_adhi",
                        speaker: "char_bima",
                        setting: "Melihat foto keluarga Bima",
                        partnerLine: "Saudara yang lebih muda disebut apa?",
                        goalQuestion: "Jawab “Adik” dalam bahasa Jawa.",
                        hint: "Gunakan kata “adhi” (atau “adik”).",
                        exampleReply: "Adhi.",
                        acceptedReplies: ["Adhi", "Adhi.", "Adhiku", "Adik", "Adikku"],
                        accessibleChoices: ["Adhi.", "Bapak.", "Ibu."]
                    ),
                ],
                communicativeGoal: "Menyebutkan Bapak, Ibu, rumah, dan menjelaskan lokasi dekat.",
                speakerPersonaId: "char_bima"
            ),
            Lesson(
                id: "offline_lesson_1_2_3",
                order: 3,
                title: "Kenalan karo Cak Rudi",
                newChallengeCount: 7,
                srsChallengeCount: 4,
                challenges: [
                    productionCheck(
                        id: "1/2/3-1",
                        order: 1,
                        senseId: "ar.noun.mas",
                        contextId: "u2_s3_prod_mas",
                        speaker: "char_bima",
                        setting: "Bima menguji sapaan umum di Jawa",
                        partnerLine: "Sapaan umum untuk kakak laki-laki apa?",
                        goalQuestion: "Tulis sapaan umum kakak laki-laki dalam bahasa Jawa.",
                        hint: "Tiga huruf: “Mas”.",
                        exampleReply: "Mas.",
                        acceptedReplies: ["Mas", "Mas.", "Mas Bima"],
                        accessibleChoices: ["Mas.", "Ibu.", "Adhi."]
                    ),
                    productionCheck(
                        id: "1/2/3-2",
                        order: 2,
                        senseId: "ar.noun.cak",
                        contextId: "u2_s3_prod_cak",
                        speaker: "char_hendra_k",
                        setting: "Cak Rudi mampir ke rumah Bima",
                        partnerLine: "Halo rek! Panggilan khas Surabaya untuk aku apa?",
                        goalQuestion: "Sapa Rudi dengan panggilan khas Surabaya untuk kakak laki-laki.",
                        hint: "Panggilan khas Surabaya: “Cak”.",
                        exampleReply: "Cak Rudi.",
                        acceptedReplies: ["Cak", "Cak.", "Cak Rudi", "Cak Rudi."],
                        accessibleChoices: ["Cak.", "Ning.", "Bapak."]
                    ),
                    productionCheck(
                        id: "1/2/3-3",
                        order: 3,
                        senseId: "ar.noun.ning",
                        contextId: "u2_s3_prod_ning",
                        speaker: "char_hendra_k",
                        setting: "Cak Rudi bertanya pasangan panggilan “Cak”",
                        partnerLine: "Kalau untuk kakak perempuan di Surabaya disebut apa?",
                        goalQuestion: "Sebutkan sapaan khas Surabaya untuk kakak perempuan.",
                        hint: "Mulai dengan N: “Ning”.",
                        exampleReply: "Ning.",
                        acceptedReplies: ["Ning", "Ning.", "Ning Wulan"],
                        accessibleChoices: ["Ning.", "Cak.", "Mas."]
                    ),
                    productionCheck(
                        id: "1/2/3-4",
                        order: 4,
                        senseId: "ar.noun.omah",
                        contextId: "u2_s3_prod_omah",
                        speaker: "char_hendra_k",
                        setting: "Cak Rudi bertanya tempat tinggalmu",
                        partnerLine: "Bapak lan Ibu lagi nang ndi?",
                        goalQuestion: "Jawab dalam bahasa Jawa: “Di rumah” (atau “Omah”).",
                        hint: "Kata untuk “rumah” adalah “omah”.",
                        exampleReply: "Nang omah.",
                        acceptedReplies: ["Omah", "Omah.", "Nang omah", "Nang omah.", "Omahku"],
                        accessibleChoices: ["Nang omah.", "Cedhak.", "Kanca."]
                    ),
                    productionCheck(
                        id: "1/2/3-5",
                        order: 5,
                        senseId: "ar.noun.bapak",
                        contextId: "u2_s3_prod_bapak",
                        speaker: "char_hendra_k",
                        setting: "Cak Rudi menanyakan keluargamu",
                        partnerLine: "Sapa yang biasa ngopi pagi di rumah?",
                        goalQuestion: "Jawab “Ayah / Bapak” dalam bahasa Jawa.",
                        hint: "Sebutkan “Bapak”.",
                        exampleReply: "Bapak.",
                        acceptedReplies: ["Bapak", "Bapak.", "Bapakku"],
                        accessibleChoices: ["Bapak.", "Ibu.", "Adhi."]
                    ),
                    productionCheck(
                        id: "1/2/3-6",
                        order: 6,
                        senseId: "ar.noun.ibu",
                        contextId: "u2_s3_prod_ibu",
                        speaker: "char_hendra_k",
                        setting: "Cak Rudi menyapa keluargamu",
                        partnerLine: "Titip salam untuk ibumu ya. Apa katanya dalam bahasa Jawa?",
                        goalQuestion: "Jawab “Ibu” dalam bahasa Jawa.",
                        hint: "Sebutkan “Ibu”.",
                        exampleReply: "Ibu.",
                        acceptedReplies: ["Ibu", "Ibu.", "Ibuku"],
                        accessibleChoices: ["Ibu.", "Bapak.", "Kanca."]
                    ),
                    productionCheck(
                        id: "1/2/3-7",
                        order: 7,
                        senseId: "ar.adj.cedhak",
                        contextId: "u2_s3_prod_cedhak",
                        speaker: "char_hendra_k",
                        setting: "Cak Rudi mengajak mampir ke warungnya",
                        partnerLine: "Warungku dekat dari sini, kan?",
                        goalQuestion: "Jawab “Dekat” dalam bahasa Jawa.",
                        hint: "Kata untuk “dekat” (“cedhak” atau “cedek”).",
                        exampleReply: "Cedhak.",
                        acceptedReplies: ["Cedhak", "Cedhak.", "Cedek", "Cedek.", "Omahku cedhak", "Omahku cedek"],
                        accessibleChoices: ["Cedhak.", "Omah.", "Cak."]
                    ),
                ],
                communicativeGoal: "Mengenalkan keluarga kepada Cak Rudi dan menerima ajakan ke warungnya.",
                speakerPersonaId: "char_hendra_k",
                isHandoffStop: true
            ),
        ]
    }

    // MARK: - Unit 3: Nang Warung Kopi (Cak Rudi -> Sinta, 3 stops, 9 core senses)

    private static var unit3Lessons: [Lesson] {
        [
            Lesson(
                id: "offline_lesson_2_1_1",
                order: 1,
                title: "Pesen Kopi & Rasa",
                newChallengeCount: 7,
                srsChallengeCount: 0,
                challenges: [
                    exposureChallenge(
                        id: "2/1/1-1",
                        order: 1,
                        speaker: "char_hendra_k",
                        instruction: "Selamat datang di Warung Cak Rudi",
                        question: "Cak Rudi mengenalkan kosakata warung dan kopi.",
                        senseIds: ["ar.noun.warung", "ar.noun.kopi", "ar.adj.ireng", "ar.adj.legi", "ar.adj.pedhes"]
                    ),
                    comprehensionCheck(
                        id: "2/1/1-2",
                        order: 2,
                        senseId: "ar.noun.warung",
                        contextId: "u3_s1_comp_warung",
                        speaker: "char_hendra_k",
                        setting: "Cak Rudi menyambutmu",
                        line: "Ayo lungguh nang warung.",
                        question: "Di mana Cak Rudi mengajakmu duduk?",
                        options: [
                            ("Di warung", true),
                            ("Di rumah", false),
                            ("Di kereta", false),
                        ]
                    ),
                    comprehensionCheck(
                        id: "2/1/1-3",
                        order: 3,
                        senseId: "ar.noun.kopi",
                        contextId: "u3_s1_comp_kopi",
                        speaker: "char_hendra_k",
                        setting: "Pelanggan memesan minuman",
                        line: "Cak, pesen kopi siji.",
                        question: "Apa yang dipesan pelanggan?",
                        options: [
                            ("Satu kopi", true),
                            ("Satu air putih", false),
                            ("Satu piring nasi", false),
                        ]
                    ),
                    comprehensionCheck(
                        id: "2/1/1-4",
                        order: 4,
                        senseId: "ar.adj.ireng",
                        contextId: "u3_s1_comp_ireng",
                        speaker: "char_hendra_k",
                        setting: "Pelanggan merinci pesanannya",
                        line: "Pesen kopi ireng siji.",
                        question: "Kopi apa yang dipesan?",
                        options: [
                            ("Kopi hitam", true),
                            ("Kopi susu", false),
                            ("Kopi dingin", false),
                        ]
                    ),
                    comprehensionCheck(
                        id: "2/1/1-5",
                        order: 5,
                        senseId: "ar.adj.legi",
                        contextId: "u3_s1_comp_legi",
                        speaker: "char_hendra_k",
                        setting: "Cak Rudi mengonfirmasi rasa teh",
                        line: "Teh iki legi.",
                        question: "Bagaimana rasa teh itu?",
                        options: [
                            ("Manis", true),
                            ("Pedas", false),
                            ("Pahit", false),
                        ]
                    ),
                    comprehensionCheck(
                        id: "2/1/1-6",
                        order: 6,
                        senseId: "ar.adj.pedhes",
                        contextId: "u3_s1_comp_pedhes",
                        speaker: "char_hendra_k",
                        setting: "Cak Rudi menyodorkan sambal terasi",
                        line: "Sambel iki pedhes pol!",
                        question: "Bagaimana rasa sambal Cak Rudi?",
                        options: [
                            ("Pedas sekali", true),
                            ("Manis sekali", false),
                            ("Asin sekali", false),
                        ]
                    ),
                    matchingPractice(
                        id: "2/1/1-7",
                        order: 7,
                        question: "Pasangkan kosakata warung dan rasa",
                        instruction: "Pasangkan kata Jawa dengan artinya.",
                        senseIds: ["ar.noun.warung", "ar.noun.kopi", "ar.adj.ireng", "ar.adj.legi", "ar.adj.pedhes"]
                    ),
                ],
                communicativeGoal: "Memahami pesanan kopi hitam dan membedakan rasa manis dan pedas di warung.",
                speakerPersonaId: "char_hendra_k"
            ),
            Lesson(
                id: "offline_lesson_2_1_2",
                order: 2,
                title: "Rasa Panganan & Matur Nuwun",
                newChallengeCount: 8,
                srsChallengeCount: 2,
                challenges: [
                    exposureChallenge(
                        id: "2/1/2-1",
                        order: 1,
                        speaker: "char_hendra_k",
                        instruction: "Rasa makanan dan ucapan sopan",
                        question: "Cak Rudi mengenalkan rasa pahit, asin, enak, dan ucapan terima kasih yang sopan.",
                        senseIds: ["ar.adj.pait", "ar.adj.asin", "ar.adj.enak", "ar.expr.matur_nuwun"]
                    ),
                    comprehensionCheck(
                        id: "2/1/2-2",
                        order: 2,
                        senseId: "ar.adj.pait",
                        contextId: "u3_s2_comp_pait",
                        speaker: "char_hendra_k",
                        setting: "Cak Rudi menjelaskan kopi tanpa gula",
                        line: "Kopi ireng gak usah legi iku pait.",
                        question: "Apa arti “pait”?",
                        options: [
                            ("Pahit", true),
                            ("Asin", false),
                            ("Manis", false),
                        ]
                    ),
                    comprehensionCheck(
                        id: "2/1/2-3",
                        order: 3,
                        senseId: "ar.adj.asin",
                        contextId: "u3_s2_comp_asin",
                        speaker: "char_hendra_k",
                        setting: "Mencicipi lauk ikan",
                        line: "Iwak iki rasane asin.",
                        question: "Bagaimana rasa ikan tersebut?",
                        options: [
                            ("Asin", true),
                            ("Pahit", false),
                            ("Manis", false),
                        ]
                    ),
                    comprehensionCheck(
                        id: "2/1/2-4",
                        order: 4,
                        senseId: "ar.adj.enak",
                        contextId: "u3_s2_comp_enak",
                        speaker: "char_hendra_k",
                        setting: "Tamu memuji masakan Cak Rudi",
                        line: "Panganan nang kene enak!",
                        question: "Apa pendapat tamu itu?",
                        options: [
                            ("Makanannya enak", true),
                            ("Makanannya terlalu pahit", false),
                            ("Warungnya sudah tutup", false),
                        ]
                    ),
                    comprehensionCheck(
                        id: "2/1/2-5",
                        order: 5,
                        senseId: "ar.expr.matur_nuwun",
                        contextId: "u3_s2_comp_matur_nuwun",
                        speaker: "char_hendra_k",
                        setting: "Pelanggan selesai menerima kopi",
                        line: "Matur nuwun, Cak!",
                        question: "Apa arti “Matur nuwun”?",
                        options: [
                            ("Terima kasih (sopan)", true),
                            ("Apa kabar?", false),
                            ("Pesan satu lagi", false),
                        ]
                    ),
                    productionCheck(
                        id: "2/1/2-6",
                        order: 6,
                        senseId: "ar.noun.warung",
                        contextId: "u3_s2_prod_warung",
                        speaker: "char_hendra_k",
                        setting: "Bima bertanya kamu di mana",
                        partnerLine: "Awakmu lagi ngopi nang ndi?",
                        goalQuestion: "Jawab dalam bahasa Jawa: “Di warung” (atau “Warung”).",
                        hint: "Kata untuk kedai makan/kopi: “warung”.",
                        exampleReply: "Nang warung.",
                        acceptedReplies: ["Warung", "Warung.", "Nang warung", "Warkop", "Nang warkop"],
                        accessibleChoices: ["Nang warung.", "Nang omah.", "Kopi ireng."]
                    ),
                    productionCheck(
                        id: "2/1/2-7",
                        order: 7,
                        senseId: "ar.noun.kopi",
                        contextId: "u3_s2_prod_kopi",
                        speaker: "char_hendra_k",
                        setting: "Cak Rudi mencatat pesananmu",
                        partnerLine: "Arep pesen minuman opo, Rek?",
                        goalQuestion: "Pesan “kopi” kepada Cak Rudi dalam bahasa Jawa.",
                        hint: "Gunakan kata “kopi”.",
                        exampleReply: "Pesen kopi siji.",
                        acceptedReplies: ["Kopi", "Kopi.", "Pesen kopi", "Pesen kopi siji", "Kopi ireng", "Pesen kopi ireng siji"],
                        accessibleChoices: ["Pesen kopi siji.", "Banyu siji.", "Enak!"]
                    ),
                    productionCheck(
                        id: "2/1/2-8",
                        order: 8,
                        senseId: "ar.adj.ireng",
                        contextId: "u3_s2_prod_ireng",
                        speaker: "char_hendra_k",
                        setting: "Cak Rudi memastikan pilihan kopimu",
                        partnerLine: "Kopine ireng opo susu?",
                        goalQuestion: "Jawab dalam bahasa Jawa bahwa kamu pilih yang “hitam”.",
                        hint: "Kata warna “hitam” dalam bahasa Jawa.",
                        exampleReply: "Kopi ireng.",
                        acceptedReplies: ["Ireng", "Ireng.", "Kopi ireng", "Pesen kopi ireng"],
                        accessibleChoices: ["Kopi ireng.", "Legi.", "Pait."]
                    ),
                ],
                communicativeGoal: "Menggambarkan rasa makanan dan mengucapkan terima kasih dengan sopan.",
                speakerPersonaId: "char_hendra_k"
            ),
            Lesson(
                id: "offline_lesson_2_1_3",
                order: 3,
                title: "Sinta Mampir Nang Warung",
                newChallengeCount: 6,
                srsChallengeCount: 4,
                challenges: [
                    productionCheck(
                        id: "2/1/3-1",
                        order: 1,
                        senseId: "ar.adj.legi",
                        contextId: "u3_s3_prod_legi",
                        speaker: "char_sinta",
                        setting: "Sinta mampir ke warung Cak Rudi",
                        partnerLine: "Teh es ini rasanya manis atau pahit?",
                        goalQuestion: "Jawab “Manis” dalam bahasa Jawa.",
                        hint: "Satu kata untuk “manis”.",
                        exampleReply: "Legi.",
                        acceptedReplies: ["Legi", "Legi.", "Rasane legi"],
                        accessibleChoices: ["Legi.", "Pait.", "Asin."]
                    ),
                    productionCheck(
                        id: "2/1/3-2",
                        order: 2,
                        senseId: "ar.adj.pedhes",
                        contextId: "u3_s3_prod_pedhes",
                        speaker: "char_sinta",
                        setting: "Sinta menanyakan sambal Cak Rudi",
                        partnerLine: "Sambel Cak Rudi iku rasane piye?",
                        goalQuestion: "Jawab “Pedas” dalam bahasa Jawa.",
                        hint: "Kata untuk “pedas” (“pedhes” atau “pedes”).",
                        exampleReply: "Pedhes.",
                        acceptedReplies: ["Pedhes", "Pedhes.", "Pedes", "Pedes.", "Pedhes pol", "Pedes pol"],
                        accessibleChoices: ["Pedhes.", "Legi.", "Asin."]
                    ),
                    productionCheck(
                        id: "2/1/3-3",
                        order: 3,
                        senseId: "ar.adj.pait",
                        contextId: "u3_s3_prod_pait",
                        speaker: "char_sinta",
                        setting: "Sinta mencicipi kopi hitam tanpa gula",
                        partnerLine: "Kopi hitam tanpa gula itu rasanya apa?",
                        goalQuestion: "Jawab “Pahit” dalam bahasa Jawa.",
                        hint: "Kata untuk “pahit”: “pait”.",
                        exampleReply: "Pait.",
                        acceptedReplies: ["Pait", "Pait.", "Rasane pait", "Kopi pait"],
                        accessibleChoices: ["Pait.", "Legi.", "Enak!"]
                    ),
                    productionCheck(
                        id: "2/1/3-4",
                        order: 4,
                        senseId: "ar.adj.asin",
                        contextId: "u3_s3_prod_asin",
                        speaker: "char_sinta",
                        setting: "Sinta mencicipi lauk di meja",
                        partnerLine: "Lauk ini terasa asin ya?",
                        goalQuestion: "Jawab “Asin” dalam bahasa Jawa.",
                        hint: "Kata untuk “asin”: “asin”.",
                        exampleReply: "Asin.",
                        acceptedReplies: ["Asin", "Asin.", "Rasane asin"],
                        accessibleChoices: ["Asin.", "Pait.", "Pedhes."]
                    ),
                    productionCheck(
                        id: "2/1/3-5",
                        order: 5,
                        senseId: "ar.adj.enak",
                        contextId: "u3_s3_prod_enak",
                        speaker: "char_sinta",
                        setting: "Selesai makan bareng Sinta",
                        partnerLine: "Piye masakan nang warung Cak Rudi?",
                        goalQuestion: "Puji makanannya dengan kata “Enak” dalam bahasa Jawa.",
                        hint: "Katakan “Enak” (atau “Enak pol”).",
                        exampleReply: "Enak!",
                        acceptedReplies: ["Enak", "Enak.", "Enak!", "Enak pol", "Enak banget"],
                        accessibleChoices: ["Enak!", "Pait.", "Asin."]
                    ),
                    productionCheck(
                        id: "2/1/3-6",
                        order: 6,
                        senseId: "ar.expr.matur_nuwun",
                        contextId: "u3_s3_prod_matur_nuwun",
                        speaker: "char_hendra_k",
                        setting: "Cak Rudi mengantarkan pesananmu sebelum kamu berangkat bersama Sinta",
                        partnerLine: "Iki pesenanmu, Rek. Ati-ati nang gunung karo Sinta ya!",
                        goalQuestion: "Ucapkan “Terima kasih” secara sopan kepada Cak Rudi.",
                        hint: "Ungkapan sopan dua kata: “Matur nuwun”.",
                        exampleReply: "Matur nuwun, Cak.",
                        acceptedReplies: ["Matur nuwun", "Matur nuwun.", "Matur nuwun cak", "Matur nuwun, Cak.", "Matur nuwun Cak Rudi", "Suwun", "Suwun cak"],
                        accessibleChoices: ["Matur nuwun, Cak.", "Pesen kopi siji.", "Enak!"]
                    ),
                ],
                communicativeGoal: "Berbincang soal rasa makanan bersama Sinta dan berterima kasih kepada Cak Rudi.",
                speakerPersonaId: "char_sinta",
                isHandoffStop: true
            ),
        ]
    }

    // MARK: - Unit 4: Nang Gunung (Sinta -> Wulan, 3 stops, 8 core senses)

    private static var unit4Lessons: [Lesson] {
        [
            Lesson(
                id: "offline_lesson_3_1_1",
                order: 1,
                title: "Hawa & Pemandangan",
                newChallengeCount: 6,
                srsChallengeCount: 0,
                challenges: [
                    exposureChallenge(
                        id: "3/1/1-1",
                        order: 1,
                        speaker: "char_sinta",
                        instruction: "Berangkat ke gunung bersama Sinta",
                        question: "Sinta mengenalkan kata untuk cuaca sejuk, kereta, dan pemandangan gunung.",
                        senseIds: ["ar.adj.adem", "ar.noun.sepur", "ar.noun.gunung", "ar.verb.ndelok"]
                    ),
                    comprehensionCheck(
                        id: "3/1/1-2",
                        order: 2,
                        senseId: "ar.adj.adem",
                        contextId: "u4_s1_comp_adem",
                        speaker: "char_sinta",
                        setting: "Sinta membuka jendela di pegunungan",
                        line: "Rek, hawane nang kene adem pol!",
                        question: "Bagaimana udara di tempat Sinta?",
                        options: [
                            ("Sejuk / dingin sekali", true),
                            ("Panas sekali", false),
                            ("Sangat pedas", false),
                        ]
                    ),
                    comprehensionCheck(
                        id: "3/1/1-3",
                        order: 3,
                        senseId: "ar.noun.sepur",
                        contextId: "u4_s1_comp_sepur",
                        speaker: "char_sinta",
                        setting: "Sinta bercerita tentang perjalanannya",
                        line: "Aku mangkat numpak sepur.",
                        question: "Sinta berangkat naik apa?",
                        options: [
                            ("Kereta api", true),
                            ("Perahu", false),
                            ("Mobil", false),
                        ]
                    ),
                    comprehensionCheck(
                        id: "3/1/1-4",
                        order: 4,
                        senseId: "ar.noun.gunung",
                        contextId: "u4_s1_comp_gunung",
                        speaker: "char_sinta",
                        setting: "Sinta menunjuk pemandangan di luar",
                        line: "Aku ndelok gunung.",
                        question: "Apa yang dilihat Sinta?",
                        options: [
                            ("Gunung", true),
                            ("Warung", false),
                            ("Rumah", false),
                        ]
                    ),
                    comprehensionCheck(
                        id: "3/1/1-5",
                        order: 5,
                        senseId: "ar.verb.ndelok",
                        contextId: "u4_s1_comp_ndelok",
                        speaker: "char_sinta",
                        setting: "Sinta mengajakmu ke jendela",
                        line: "Ayo ndelok gunung saka sepur!",
                        question: "Apa arti “ndelok”?",
                        options: [
                            ("Melihat", true),
                            ("Pulang", false),
                            ("Memesan", false),
                        ]
                    ),
                    Challenge(
                        id: "3/1/1-6",
                        order: 6,
                        question: "Susun kalimat: “Aku melihat gunung dari kereta.”",
                        instruction: "Susun kata dalam bahasa Jawa.",
                        type: .ordering,
                        wordToLearn: "sepur",
                        payload: .ordering(
                            wordBank: ["gunung", "sepur", "Aku", "saka", "ndelok"],
                            correctAnswers: ["Aku", "ndelok", "gunung", "saka", "sepur"]
                        ),
                        assessedSenseIds: ["ar.verb.ndelok", "ar.noun.gunung", "ar.noun.sepur"],
                        skill: .supportedPractice,
                        contextId: "u4_s1_ord_sepur",
                        speakerPersonaId: "char_sinta"
                    ),
                ],
                communicativeGoal: "Menggambarkan udara sejuk dan perjalanan melihat gunung dari kereta.",
                speakerPersonaId: "char_sinta"
            ),
            Lesson(
                id: "offline_lesson_3_1_2",
                order: 2,
                title: "Wektu & Mulih",
                newChallengeCount: 9,
                srsChallengeCount: 2,
                challenges: [
                    exposureChallenge(
                        id: "3/1/2-1",
                        order: 1,
                        speaker: "char_sinta",
                        instruction: "Menyebutkan waktu dan berpamitan pulang",
                        question: "Sinta mengenalkan pagi, siang, malam, dan pulang.",
                        senseIds: ["ar.noun.esuk", "ar.noun.awan", "ar.noun.bengi", "ar.verb.mulih"]
                    ),
                    comprehensionCheck(
                        id: "3/1/2-2",
                        order: 2,
                        senseId: "ar.noun.esuk",
                        contextId: "u4_s2_comp_esuk",
                        speaker: "char_sinta",
                        setting: "Jadwal kereta Sinta",
                        line: "Sepure mangkat esuk.",
                        question: "Kapan kereta berangkat?",
                        options: [
                            ("Pagi", true),
                            ("Siang", false),
                            ("Malam", false),
                        ]
                    ),
                    comprehensionCheck(
                        id: "3/1/2-3",
                        order: 3,
                        senseId: "ar.noun.awan",
                        contextId: "u4_s2_comp_awan",
                        speaker: "char_sinta",
                        setting: "Rencana makan bersama",
                        line: "Awan iki ayo mangan nang warung.",
                        question: "Kapan Sinta mengajak makan?",
                        options: [
                            ("Siang ini", true),
                            ("Pagi ini", false),
                            ("Malam ini", false),
                        ]
                    ),
                    comprehensionCheck(
                        id: "3/1/2-4",
                        order: 4,
                        senseId: "ar.noun.bengi",
                        contextId: "u4_s2_comp_bengi",
                        speaker: "char_sinta",
                        setting: "Cuaca di penginapan gunung",
                        line: "Bengi iki hawane adem pol.",
                        question: "Kapan udara terasa dingin sekali?",
                        options: [
                            ("Malam ini", true),
                            ("Pagi ini", false),
                            ("Siang ini", false),
                        ]
                    ),
                    comprehensionCheck(
                        id: "3/1/2-5",
                        order: 5,
                        senseId: "ar.verb.mulih",
                        contextId: "u4_s2_comp_mulih",
                        speaker: "char_sinta",
                        setting: "Selesai jalan-jalan",
                        line: "Aku arep mulih dhisik.",
                        question: "Apa yang akan dilakukan Sinta?",
                        options: [
                            ("Pulang dulu", true),
                            ("Melihat gunung", false),
                            ("Minum kopi", false),
                        ]
                    ),
                    productionCheck(
                        id: "3/1/2-6",
                        order: 6,
                        senseId: "ar.adj.adem",
                        contextId: "u4_s2_prod_adem",
                        speaker: "char_sinta",
                        setting: "Keluar dari stasiun pegunungan",
                        partnerLine: "Piye hawane nang kene?",
                        goalQuestion: "Jawab dalam bahasa Jawa bahwa udaranya “sejuk / dingin”.",
                        hint: "Satu kata untuk “sejuk / dingin”.",
                        exampleReply: "Adem.",
                        acceptedReplies: ["Adem", "Adem.", "Adem pol", "Hawane adem", "Hawane adem pol"],
                        accessibleChoices: ["Adem.", "Sepur.", "Mulih."]
                    ),
                    productionCheck(
                        id: "3/1/2-7",
                        order: 7,
                        senseId: "ar.noun.sepur",
                        contextId: "u4_s2_prod_sepur",
                        speaker: "char_sinta",
                        setting: "Bercerita tentang perjalanan ke gunung",
                        partnerLine: "Awakmu mrene numpak opo?",
                        goalQuestion: "Jawab “Kereta api” dalam bahasa Jawa.",
                        hint: "Kata untuk “kereta api”.",
                        exampleReply: "Sepur.",
                        acceptedReplies: ["Sepur", "Sepur.", "Numpak sepur", "Aku numpak sepur"],
                        accessibleChoices: ["Sepur.", "Gunung.", "Esuk."]
                    ),
                    productionCheck(
                        id: "3/1/2-8",
                        order: 8,
                        senseId: "ar.noun.gunung",
                        contextId: "u4_s2_prod_gunung",
                        speaker: "char_sinta",
                        setting: "Memandang jendela kereta",
                        partnerLine: "Saka sepur, awakmu ndelok opo?",
                        goalQuestion: "Jawab “Gunung” dalam bahasa Jawa.",
                        hint: "Sebutkan “Gunung”.",
                        exampleReply: "Gunung.",
                        acceptedReplies: ["Gunung", "Gunung.", "Ndelok gunung", "Aku ndelok gunung"],
                        accessibleChoices: ["Gunung.", "Sepur.", "Adem."]
                    ),
                    productionCheck(
                        id: "3/1/2-9",
                        order: 9,
                        senseId: "ar.verb.ndelok",
                        contextId: "u4_s2_prod_ndelok",
                        speaker: "char_sinta",
                        setting: "Di beranda penginapan",
                        partnerLine: "Lagi ngopo nang njaba?",
                        goalQuestion: "Katakan kamu sedang “melihat gunung” dalam bahasa Jawa.",
                        hint: "Kata kerja untuk “melihat” adalah “ndelok”.",
                        exampleReply: "Ndelok gunung.",
                        acceptedReplies: ["Ndelok", "Ndelok.", "Ndelok gunung", "Aku ndelok gunung", "Aku ndelok"],
                        accessibleChoices: ["Ndelok gunung.", "Mulih.", "Adem."]
                    ),
                ],
                communicativeGoal: "Menyebut waktu (pagi, siang, malam) dan menceritakan perjalanan pulang.",
                speakerPersonaId: "char_sinta"
            ),
            Lesson(
                id: "offline_lesson_3_1_3",
                order: 3,
                title: "Wulan Ajak Dolan",
                newChallengeCount: 4,
                srsChallengeCount: 4,
                challenges: [
                    productionCheck(
                        id: "3/1/3-1",
                        order: 1,
                        senseId: "ar.noun.esuk",
                        contextId: "u4_s3_prod_esuk",
                        speaker: "char_wulan",
                        setting: "Wulan bergabung merencanakan perjalanan ke pantai",
                        partnerLine: "Kapan enake berangkat, pagi atau malam?",
                        goalQuestion: "Jawab “Pagi” dalam bahasa Jawa.",
                        hint: "Kata untuk “pagi” (“esuk” atau “isuk”).",
                        exampleReply: "Esuk.",
                        acceptedReplies: ["Esuk", "Esuk.", "Isuk", "Isuk.", "Esuk iki", "Isuk iki"],
                        accessibleChoices: ["Esuk.", "Awan.", "Bengi."]
                    ),
                    productionCheck(
                        id: "3/1/3-2",
                        order: 2,
                        senseId: "ar.noun.awan",
                        contextId: "u4_s3_prod_awan",
                        speaker: "char_wulan",
                        setting: "Wulan menanyakan jadwal makan siang",
                        partnerLine: "Kita makan siang jam berapa? Apa kata “siang” dalam bahasa Jawa?",
                        goalQuestion: "Tulis kata “siang” dalam bahasa Jawa.",
                        hint: "Kata untuk “siang”: “awan”.",
                        exampleReply: "Awan.",
                        acceptedReplies: ["Awan", "Awan.", "Awan iki"],
                        accessibleChoices: ["Awan.", "Esuk.", "Bengi."]
                    ),
                    productionCheck(
                        id: "3/1/3-3",
                        order: 3,
                        senseId: "ar.noun.bengi",
                        contextId: "u4_s3_prod_bengi",
                        speaker: "char_wulan",
                        setting: "Wulan menanyakan kapan udara paling dingin",
                        partnerLine: "Udara gunung paling dingin waktu apa?",
                        goalQuestion: "Jawab “Malam” dalam bahasa Jawa.",
                        hint: "Kata untuk “malam”: “bengi”.",
                        exampleReply: "Bengi.",
                        acceptedReplies: ["Bengi", "Bengi.", "Bengi iki"],
                        accessibleChoices: ["Bengi.", "Esuk.", "Awan."]
                    ),
                    productionCheck(
                        id: "3/1/3-4",
                        order: 4,
                        senseId: "ar.verb.mulih",
                        contextId: "u4_s3_prod_mulih",
                        speaker: "char_wulan",
                        setting: "Sebelum berangkat ke pantai besok",
                        partnerLine: "Wis bengi, ayo istirahat. Apa kata “pulang” dalam bahasa Jawa?",
                        goalQuestion: "Katakan kamu mau “pulang” dalam bahasa Jawa.",
                        hint: "Kata kerja untuk “pulang”: “mulih”.",
                        exampleReply: "Mulih.",
                        acceptedReplies: ["Mulih", "Mulih.", "Moleh", "Aku mulih", "Arep mulih", "Aku arep mulih"],
                        accessibleChoices: ["Mulih.", "Ndelok.", "Adem."]
                    ),
                ],
                communicativeGoal: "Menggunakan kosakata waktu bersama Wulan sebelum berangkat ke pantai.",
                speakerPersonaId: "char_wulan",
                isHandoffStop: true
            ),
        ]
    }

    // MARK: - Unit 5: Dolan nang Pantai (Wulan -> Bima, 3 stops, 6 core senses)

    private static var unit5Lessons: [Lesson] {
        [
            Lesson(
                id: "offline_lesson_3_2_1",
                order: 1,
                title: "Ayo Ndelok Ombak",
                newChallengeCount: 8,
                srsChallengeCount: 0,
                challenges: [
                    exposureChallenge(
                        id: "3/2/1-1",
                        order: 1,
                        speaker: "char_wulan",
                        instruction: "Tiba di pantai bersama Wulan",
                        question: "Wulan mengenalkan kosakata pantai dan ajakan jalan-jalan.",
                        senseIds: ["ar.noun.segara", "ar.noun.wedhi", "ar.noun.prau", "ar.noun.iwak", "ar.verb.melu", "ar.verb.dolan"]
                    ),
                    matchingPractice(
                        id: "3/2/1-2",
                        order: 2,
                        question: "Pasangkan kosakata di pantai",
                        instruction: "Pasangkan kata Jawa dengan artinya.",
                        senseIds: ["ar.noun.segara", "ar.noun.wedhi", "ar.noun.prau", "ar.noun.iwak"]
                    ),
                    comprehensionCheck(
                        id: "3/2/1-3",
                        order: 3,
                        senseId: "ar.noun.segara",
                        contextId: "u5_s1_comp_segara",
                        speaker: "char_wulan",
                        setting: "Wulan memandang cakrawala biru",
                        line: "Ayo ndelok segara!",
                        question: "Apa arti “segara”?",
                        options: [
                            ("Laut", true),
                            ("Gunung", false),
                            ("Pasir", false),
                        ]
                    ),
                    comprehensionCheck(
                        id: "3/2/1-4",
                        order: 4,
                        senseId: "ar.noun.wedhi",
                        contextId: "u5_s1_comp_wedhi",
                        speaker: "char_wulan",
                        setting: "Wulan berjalan tanpa alas kaki di tepi pantai",
                        line: "Wedhi nang kene alus.",
                        question: "Apa yang terasa halus menurut Wulan?",
                        options: [
                            ("Pasir", true),
                            ("Ikan", false),
                            ("Perahu", false),
                        ]
                    ),
                    comprehensionCheck(
                        id: "3/2/1-5",
                        order: 5,
                        senseId: "ar.noun.prau",
                        contextId: "u5_s1_comp_prau",
                        speaker: "char_wulan",
                        setting: "Wulan menunjuk ke tengah laut",
                        line: "Ana prau nang segara.",
                        question: "Apa yang ada di tengah laut?",
                        options: [
                            ("Perahu", true),
                            ("Kereta api", false),
                            ("Warung", false),
                        ]
                    ),
                    comprehensionCheck(
                        id: "3/2/1-6",
                        order: 6,
                        senseId: "ar.noun.iwak",
                        contextId: "u5_s1_comp_iwak",
                        speaker: "char_wulan",
                        setting: "Di warung pinggir pantai",
                        line: "Iwak bakar nang kene enak!",
                        question: "Apa yang enak menurut Wulan?",
                        options: [
                            ("Ikan bakar", true),
                            ("Kopi pahit", false),
                            ("Air dingin", false),
                        ]
                    ),
                    comprehensionCheck(
                        id: "3/2/1-7",
                        order: 7,
                        senseId: "ar.verb.melu",
                        contextId: "u5_s1_comp_melu",
                        speaker: "char_wulan",
                        setting: "Wulan mengajakmu melihat ombak",
                        line: "Awakmu melu ndelok ombak?",
                        question: "Apa yang ditanyakan Wulan?",
                        options: [
                            ("Apakah kamu ikut melihat ombak?", true),
                            ("Apakah kamu sudah pulang?", false),
                            ("Apakah kamu capek?", false),
                        ]
                    ),
                    comprehensionCheck(
                        id: "3/2/1-8",
                        order: 8,
                        senseId: "ar.verb.dolan",
                        contextId: "u5_s1_comp_dolan",
                        speaker: "char_wulan",
                        setting: "Wulan mengajakmu di hari libur",
                        line: "Ayo dolan bareng kanca!",
                        question: "Apa arti “dolan”?",
                        options: [
                            ("Main / jalan-jalan", true),
                            ("Minum air", false),
                            ("Memesan makanan", false),
                        ]
                    ),
                ],
                communicativeGoal: "Mengenali kosakata pantai dan memahami ajakan jalan-jalan.",
                speakerPersonaId: "char_wulan"
            ),
            Lesson(
                id: "offline_lesson_3_2_2",
                order: 2,
                title: "Ajak Kanca Dolan",
                newChallengeCount: 4,
                srsChallengeCount: 2,
                challenges: [
                    productionCheck(
                        id: "3/2/2-1",
                        order: 1,
                        senseId: "ar.noun.segara",
                        contextId: "u5_s2_prod_segara",
                        speaker: "char_wulan",
                        setting: "Merencanakan liburan bersama Wulan",
                        partnerLine: "Mari saka gunung, ayo ndelok laut!",
                        goalQuestion: "Sebutkan kata “laut” dalam bahasa Jawa.",
                        hint: "Kata untuk “laut”: “segara”.",
                        exampleReply: "Segara.",
                        acceptedReplies: ["Segara", "Segara.", "Segoro", "Nang segara", "Ayo nang segara"],
                        accessibleChoices: ["Segara.", "Wedhi.", "Prau."]
                    ),
                    productionCheck(
                        id: "3/2/2-2",
                        order: 2,
                        senseId: "ar.noun.wedhi",
                        contextId: "u5_s2_prod_wedhi",
                        speaker: "char_wulan",
                        setting: "Duduk di tepi pantai bersama Wulan",
                        partnerLine: "Yang terhampar di tepi pantai itu apa?",
                        goalQuestion: "Jawab “Pasir” dalam bahasa Jawa.",
                        hint: "Kata untuk “pasir” memakai dh: “wedhi”.",
                        exampleReply: "Wedhi.",
                        acceptedReplies: ["Wedhi", "Wedhi."],
                        accessibleChoices: ["Wedhi.", "Iwak.", "Segara."]
                    ),
                    productionCheck(
                        id: "3/2/2-3",
                        order: 3,
                        senseId: "ar.noun.prau",
                        contextId: "u5_s2_prod_prau",
                        speaker: "char_wulan",
                        setting: "Melihat nelayan melaut",
                        partnerLine: "Nelayan melaut naik apa?",
                        goalQuestion: "Jawab “Perahu” dalam bahasa Jawa.",
                        hint: "Kata untuk “perahu”: “prau”.",
                        exampleReply: "Prau.",
                        acceptedReplies: ["Prau", "Prau.", "Ndelok prau"],
                        accessibleChoices: ["Prau.", "Sepur.", "Wedhi."]
                    ),
                    productionCheck(
                        id: "3/2/2-4",
                        order: 4,
                        senseId: "ar.verb.dolan",
                        contextId: "u5_s2_prod_dolan",
                        speaker: "char_wulan",
                        setting: "Wulan menanyakan rencanamu minggu depan",
                        partnerLine: "Minggu ngarep awakmu arep ngopo karo kanca?",
                        goalQuestion: "Jawab “Jalan-jalan / main” dalam bahasa Jawa.",
                        hint: "Kata untuk “main / jalan-jalan”: “dolan”.",
                        exampleReply: "Dolan.",
                        acceptedReplies: ["Dolan", "Dolan.", "Ayo dolan", "Aku dolan", "Dolan nang segara"],
                        accessibleChoices: ["Dolan.", "Mulih.", "Mangan."]
                    ),
                ],
                communicativeGoal: "Menggunakan kosakata pantai secara mandiri bersama Wulan.",
                speakerPersonaId: "char_wulan"
            ),
            Lesson(
                id: "offline_lesson_3_2_3",
                order: 3,
                title: "Ngumpul Bareng Kanca",
                newChallengeCount: 2,
                srsChallengeCount: 2,
                challenges: [
                    productionCheck(
                        id: "3/2/3-1",
                        order: 1,
                        senseId: "ar.noun.iwak",
                        contextId: "u5_s3_prod_iwak",
                        speaker: "char_bima",
                        setting: "Bima bergabung makan siang di pantai",
                        partnerLine: "Nang pantai iki enake mangan opo?",
                        goalQuestion: "Jawab “Ikan” dalam bahasa Jawa.",
                        hint: "Kata untuk “ikan”: “iwak”.",
                        exampleReply: "Iwak.",
                        acceptedReplies: ["Iwak", "Iwak.", "Mangan iwak", "Pesen iwak"],
                        accessibleChoices: ["Iwak.", "Prau.", "Wedhi."]
                    ),
                    productionCheck(
                        id: "3/2/3-2",
                        order: 2,
                        senseId: "ar.verb.melu",
                        contextId: "u5_s3_prod_melu",
                        speaker: "char_bima",
                        setting: "Bima mengajak semuanya foto di pinggir pantai",
                        partnerLine: "Awakmu melu foto bareng nang pinggir segara?",
                        goalQuestion: "Jawab dalam bahasa Jawa bahwa kamu “ikut”.",
                        hint: "Kata untuk “ikut”: “melu”.",
                        exampleReply: "Aku melu!",
                        acceptedReplies: ["Melu", "Melu.", "Melu!", "Aku melu", "Aku melu!", "Aku melu dolan"],
                        accessibleChoices: ["Aku melu!", "Mulih.", "Durung."]
                    ),
                ],
                communicativeGoal: "Merayakan perjalanan bersama Wulan dan Bima dengan percakapan pantai mandiri.",
                speakerPersonaId: "char_bima",
                isHandoffStop: true
            ),
        ]
    }
}
