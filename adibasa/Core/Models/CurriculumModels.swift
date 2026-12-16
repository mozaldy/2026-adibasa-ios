import Foundation

// MARK: - Sections, Units, Lessons, Challenges (Firestore-compatible + Offline Fallback)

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

    static func decode(documentId: String, data: [String: Any]) -> LearningUnit {
        LearningUnit(
            id: documentId,
            order: (data["order"] as? Int) ?? 0,
            title: (data["title"] as? String) ?? "Unit",
            description: (data["description"] as? String) ?? "",
            reviewLessonId: data["review_lesson_id"] as? String,
            landscape: (data["landscape"] as? String).flatMap { JourneyLandscape(rawValue: $0.lowercased()) }
        )
    }
}

nonisolated enum ChallengeType: String, Sendable {
    case multipleChoice = "multiple_choice"
    case reply = "reply"
    case ordering = "ordering"
    case matchingCards = "matching_cards"

    init(raw: String?) {
        switch raw {
        case "multiple_choice", "multiple_options": self = .multipleChoice
        case "reply": self = .reply
        case "ordering": self = .ordering
        case "matching_cards": self = .matchingCards
        default: self = .multipleChoice
        }
    }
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
}

nonisolated enum ChallengePayload: Hashable, Sendable {
    case reply(CafeLesson.Reply)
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

    static func decode(lessonLogicalId: String, data: [String: Any]) -> Challenge? {
        let order = (data["order"] as? Int) ?? 0
        let id = "\(lessonLogicalId)-\(order)"
        let type = ChallengeType(raw: data["type"] as? String)
        let question = (data["question"] as? String) ?? ""
        let instruction = (data["instruction"] as? String) ?? ""
        let wordToLearn = data["word_to_learn"] as? String

        let payload: ChallengePayload
        let scene = (data["scene"] as? String).flatMap(CafeLesson.Scene.init(rawValue:))
        switch type {
        case .reply:
            guard scene == .bima, let expected = data["expected_reply"] as? String,
                  let answer = CafeLesson.Reply(rawValue: expected) else { return nil }
            payload = .reply(answer)
        case .multipleChoice:
            let raw = (data["options"] as? [[String: Any]]) ?? []
            let opts = raw.compactMap { d -> ChallengeOption? in
                guard let text = d["text"] as? String else { return nil }
                return ChallengeOption(text: text, correct: (d["correct"] as? Bool) ?? false)
            }
            payload = .multipleChoice(options: opts)
        case .ordering:
            let bank = (data["word_bank"] as? [String]) ?? []
            let correct = (data["correct_answers"] as? [String]) ?? []
            payload = .ordering(wordBank: bank, correctAnswers: correct)
        case .matchingCards:
            let raw = (data["cards"] as? [[String: Any]]) ?? []
            let cards = raw.compactMap { d -> MatchingCard? in
                guard let jawa = d["jawa"] as? String, let indo = d["indonesia"] as? String else { return nil }
                return MatchingCard(jawa: jawa, indonesia: indo)
            }
            payload = .matchingCards(cards: cards)
        }

        return Challenge(
            id: id,
            order: order,
            question: question,
            instruction: instruction,
            type: type,
            wordToLearn: wordToLearn,
            payload: payload,
            scene: scene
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
            challenges: challenges
        )
    }
}

/// Local fallback starter curriculum so Belajar works immediately offline & for guests
/// even when Firestore isn't reachable. Replaced seamlessly when Firestore data loads.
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
                    title: "Sapaan Bendina",
                    description: "Ketemu konco nang stasiun, nyapa lan takon kabar.",
                    reviewLessonId: nil,
                    landscape: .village
                ),
                LearningUnit(
                    id: "offline_unit_1_2",
                    order: 2,
                    title: "Anggota Kulawarga",
                    description: "Jeneng sebutan wong tuwa, dulur, lan kanca akrab.",
                    reviewLessonId: nil,
                    landscape: .city
                ),
            ]
        case "offline_sec_2":
            return [
                LearningUnit(
                    id: "offline_unit_2_1",
                    order: 1,
                    title: "Nang Warung Kopi",
                    description: "Ngombe, mangan, lan ngobrol nang warkop pinggir Kali Mas.",
                    reviewLessonId: nil,
                    landscape: .river
                ),
            ]
        case "offline_sec_3":
            return [
                LearningUnit(
                    id: "offline_unit_3_1",
                    order: 1,
                    title: "Nang Gunung",
                    description: "Ngomongake hawa lan pemandangan saka sepur.",
                    reviewLessonId: nil,
                    landscape: .mountain
                ),
                LearningUnit(
                    id: "offline_unit_3_2",
                    order: 2,
                    title: "Dolan nang Pantai",
                    description: "Ajak konco dolan lan ndelok ombak.",
                    reviewLessonId: nil,
                    landscape: .beach
                ),
            ]
        default:
            return []
        }
    }

    static func lessons(for unitId: String) -> [Lesson] {
        switch unitId {
        case "offline_unit_1_1":
            return [
                Lesson(
                    id: "offline_lesson_1_1_1",
                    order: 1,
                    title: "Sapaan & Kabar",
                    newChallengeCount: 3,
                    srsChallengeCount: 0,
                    challenges: [
                        Challenge(
                            id: "1/1/1-1",
                            order: 1,
                            question: "Piye kabare, Rek?",
                            instruction: "Pilih arti yang paling tepat dalam bahasa Indonesia.",
                            type: .multipleChoice,
                            wordToLearn: "piye",
                            payload: .multipleChoice(options: [
                                ChallengeOption(text: "Bagaimana kabarnya, teman-teman?", correct: true),
                                ChallengeOption(text: "Mau pergi ke mana hari ini?", correct: false),
                                ChallengeOption(text: "Sudah makan siang belum?", correct: false),
                                ChallengeOption(text: "Sampai ketemu besok ya", correct: false),
                            ])
                        ),
                        Challenge(
                            id: "1/1/1-2",
                            order: 2,
                            question: "Pasangake tembung Jawa karo artine",
                            instruction: "Pasangkan kata dengan artinya.",
                            type: .matchingCards,
                            wordToLearn: "matur nuwun",
                            payload: .matchingCards(cards: [
                                MatchingCard(jawa: "Matur nuwun", indonesia: "Terima kasih"),
                                MatchingCard(jawa: "Apik", indonesia: "Baik / bagus"),
                                MatchingCard(jawa: "Mangan", indonesia: "Makan"),
                                MatchingCard(jawa: "Ngombe", indonesia: "Minum"),
                            ])
                        ),
                        Challenge(
                            id: "1/1/1-3",
                            order: 3,
                            question: "Susun dadi ukara: \"Aku mau pulang dulu\"",
                            instruction: "Susun kata menjadi kalimat yang tepat.",
                            type: .ordering,
                            wordToLearn: "mulih",
                            payload: .ordering(
                                wordBank: ["dhisik", "Aku", "mulih", "arep"],
                                correctAnswers: ["Aku", "arep", "mulih", "dhisik"]
                            )
                        ),
                    ]
                ),
                Lesson(
                    id: "offline_lesson_1_1_2",
                    order: 2,
                    title: "Tindak-tanduk & Wektu",
                    newChallengeCount: 2,
                    srsChallengeCount: 0,
                    challenges: [
                        Challenge(
                            id: "1/1/2-1",
                            order: 1,
                            question: "Apa artine tembung \"esuk\"?",
                            instruction: "Pilih jawaban yang benar.",
                            type: .multipleChoice,
                            wordToLearn: "esuk",
                            payload: .multipleChoice(options: [
                                ChallengeOption(text: "Pagi", correct: true),
                                ChallengeOption(text: "Malam", correct: false),
                                ChallengeOption(text: "Sore", correct: false),
                                ChallengeOption(text: "Kemarin", correct: false),
                            ])
                        ),
                        Challenge(
                            id: "1/1/2-2",
                            order: 2,
                            question: "Pasangake tembung wektu iki",
                            instruction: "Pasangkan kata Jawa dan Indonesia.",
                            type: .matchingCards,
                            wordToLearn: "bengi",
                            payload: .matchingCards(cards: [
                                MatchingCard(jawa: "Esuk", indonesia: "Pagi"),
                                MatchingCard(jawa: "Awan", indonesia: "Siang"),
                                MatchingCard(jawa: "Sore", indonesia: "Sore"),
                                MatchingCard(jawa: "Bengi", indonesia: "Malam"),
                            ])
                        ),
                    ]
                ),
            ]
        case "offline_unit_1_2":
            return [
                Lesson(
                    id: "offline_lesson_1_2_1",
                    order: 1,
                    title: "Dulur & Kanca",
                    newChallengeCount: 2,
                    srsChallengeCount: 0,
                    challenges: [
                        Challenge(
                            id: "1/2/1-1",
                            order: 1,
                            question: "Pasangake sebutan kulawarga",
                            instruction: "Pasangkan kata dengan artinya.",
                            type: .matchingCards,
                            wordToLearn: "adhi",
                            payload: .matchingCards(cards: [
                                MatchingCard(jawa: "Adhi", indonesia: "Adik"),
                                MatchingCard(jawa: "Mas / Cak", indonesia: "Kakak laki-laki"),
                                MatchingCard(jawa: "Mbak / Ning", indonesia: "Kakak perempuan"),
                                MatchingCard(jawa: "Kanca", indonesia: "Teman"),
                            ])
                        ),
                        Challenge(
                            id: "1/2/1-2",
                            order: 2,
                            question: "Susun ukara: \"Rumahku dekat pasar\"",
                            instruction: "Urutkan kata berikut.",
                            type: .ordering,
                            wordToLearn: "omah",
                            payload: .ordering(
                                wordBank: ["pasar", "Omahku", "cedhak"],
                                correctAnswers: ["Omahku", "cedhak", "pasar"]
                            )
                        ),
                    ]
                ),
            ]
        case "offline_unit_2_1":
            return [
                Lesson(
                    id: "offline_lesson_2_1_1",
                    order: 1,
                    title: "Pesen Kopi & Panganan",
                    newChallengeCount: 2,
                    srsChallengeCount: 0,
                    challenges: [
                        Challenge(
                            id: "2/1/1-1",
                            order: 1,
                            question: "Cak, pesen kopi ireng siji gak usah legi-legi.",
                            instruction: "Apa arti kalimat itu?",
                            type: .multipleChoice,
                            wordToLearn: "legi",
                            payload: .multipleChoice(options: [
                                ChallengeOption(text: "Mas, pesan kopi hitam satu jangan terlalu manis.", correct: true),
                                ChallengeOption(text: "Mas, pesan es teh dua yang sangat manis.", correct: false),
                                ChallengeOption(text: "Mas, warungnya tutup jam berapa?", correct: false),
                                ChallengeOption(text: "Mas, minta tambah gula lagi ya.", correct: false),
                            ])
                        ),
                        Challenge(
                            id: "2/1/1-2",
                            order: 2,
                            question: "Pasangake rasa panganan",
                            instruction: "Pasangkan kata dengan artinya.",
                            type: .matchingCards,
                            wordToLearn: "pedhes",
                            payload: .matchingCards(cards: [
                                MatchingCard(jawa: "Legi", indonesia: "Manis"),
                                MatchingCard(jawa: "Pedhes", indonesia: "Pedas"),
                                MatchingCard(jawa: "Pait", indonesia: "Pahit"),
                                MatchingCard(jawa: "Asin", indonesia: "Asin"),
                            ])
                        ),
                    ]
                ),
            ]
        case "offline_unit_3_1":
            return [
                Lesson(
                    id: "offline_lesson_3_1_1",
                    order: 1,
                    title: "Hawa & Pemandangan",
                    newChallengeCount: 2,
                    srsChallengeCount: 0,
                    challenges: [
                        Challenge(
                            id: "3/1/1-1",
                            order: 1,
                            question: "Rek, hawane nang kene adem pol!",
                            instruction: "Apa arti kalimat ini?",
                            type: .multipleChoice,
                            wordToLearn: "adem",
                            payload: .multipleChoice(options: [
                                ChallengeOption(text: "Teman-teman, di sini panas sekali!", correct: false),
                                ChallengeOption(text: "Teman-teman, udara di sini sejuk sekali!", correct: true),
                                ChallengeOption(text: "Teman-teman, di sini hujan deras!", correct: false),
                            ])
                        ),
                        Challenge(
                            id: "3/1/1-2",
                            order: 2,
                            question: "Aku melihat gunung dari kereta.",
                            instruction: "Susun kalimat ini dalam bahasa Jawa.",
                            type: .ordering,
                            wordToLearn: "sepur",
                            payload: .ordering(
                                wordBank: ["gunung", "sepur", "Aku", "saka", "ndelok"],
                                correctAnswers: ["Aku", "ndelok", "gunung", "saka", "sepur"]
                            )
                        ),
                    ]
                ),
            ]
        case "offline_unit_3_2":
            return [
                Lesson(
                    id: "offline_lesson_3_2_1",
                    order: 1,
                    title: "Ayo Ndelok Ombak",
                    newChallengeCount: 2,
                    srsChallengeCount: 0,
                    challenges: [
                        Challenge(
                            id: "3/2/1-1",
                            order: 1,
                            question: "Opo ae sing ana nang pantai?",
                            instruction: "Pasangkan kata dengan artinya.",
                            type: .matchingCards,
                            wordToLearn: "segara",
                            payload: .matchingCards(cards: [
                                MatchingCard(jawa: "Segara", indonesia: "Laut"),
                                MatchingCard(jawa: "Wedhi", indonesia: "Pasir"),
                                MatchingCard(jawa: "Prau", indonesia: "Perahu"),
                                MatchingCard(jawa: "Iwak", indonesia: "Ikan"),
                            ])
                        ),
                        Challenge(
                            id: "3/2/1-2",
                            order: 2,
                            question: "Koen melu ndelok ombak, gak?",
                            instruction: "Pilih arti yang paling tepat.",
                            type: .multipleChoice,
                            wordToLearn: "melu",
                            payload: .multipleChoice(options: [
                                ChallengeOption(text: "Kamu sudah melihat ombak tadi?", correct: false),
                                ChallengeOption(text: "Kamu takut ombak besar?", correct: false),
                                ChallengeOption(text: "Kamu ikut melihat ombak, tidak?", correct: true),
                            ])
                        ),
                    ]
                ),
            ]
        default:
            return []
        }
    }
}
