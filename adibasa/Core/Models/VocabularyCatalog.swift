import Foundation

nonisolated enum VocabularyRegister: String, Codable, Hashable, Sendable {
    case ngoko
    case krama
    case kramaInggil = "krama_inggil"

    var badge: String {
        switch self {
        case .ngoko: "Ngoko"
        case .krama: "Krama"
        case .kramaInggil: "Krama Inggil"
        }
    }
}

nonisolated enum ContentReviewStatus: Hashable, Sendable {
    case reviewed
    case needsNativeReview(reason: String)

    var needsReview: Bool {
        if case .needsNativeReview = self { return true }
        return false
    }

    var note: String? {
        if case .needsNativeReview(let reason) = self { return reason }
        return nil
    }
}

nonisolated struct GuidedPracticeOption: Hashable, Identifiable, Sendable {
    var id: String { text }
    let text: String
    let correct: Bool
}

/// Authored offline guided practice card for Ngobrol, focused retries and spaced review.
/// Uses deterministic whole-utterance evaluation without requiring model downloads or generative grading.
nonisolated struct GuidedPracticeCard: Hashable, Sendable {
    let contextId: String
    let partnerPersonaId: String
    let settingLabel: String
    let partnerLine: String
    let partnerTranslation: String
    let goalIndonesian: String
    let hint: String
    let exampleReply: String
    let acceptedReplies: [String]
    let fallbackExplanation: String
    /// Optional fresh-context comprehension check for focused retries & review.
    let comprehensionContextId: String
    let comprehensionLine: String
    let comprehensionQuestion: String
    let comprehensionOptions: [GuidedPracticeOption]
    let accessibleReplyChoices: [String]

    init(
        contextId: String,
        partnerPersonaId: String,
        settingLabel: String,
        partnerLine: String,
        partnerTranslation: String,
        goalIndonesian: String,
        hint: String,
        exampleReply: String,
        acceptedReplies: [String],
        fallbackExplanation: String,
        comprehensionContextId: String,
        comprehensionLine: String,
        comprehensionQuestion: String,
        comprehensionOptions: [GuidedPracticeOption],
        accessibleReplyChoices: [String] = []
    ) {
        self.contextId = contextId
        self.partnerPersonaId = partnerPersonaId
        self.settingLabel = settingLabel
        self.partnerLine = partnerLine
        self.partnerTranslation = partnerTranslation
        self.goalIndonesian = goalIndonesian
        self.hint = hint
        self.exampleReply = exampleReply
        self.acceptedReplies = acceptedReplies
        self.fallbackExplanation = fallbackExplanation
        self.comprehensionContextId = comprehensionContextId
        self.comprehensionLine = comprehensionLine
        self.comprehensionQuestion = comprehensionQuestion
        self.comprehensionOptions = comprehensionOptions
        self.accessibleReplyChoices = accessibleReplyChoices
    }
}

/// Immutable editorial record for a dictionary word sense or everyday Ngoko Arekan phrase.
/// Shared across Belajar lessons, Kamus, guided Ngobrol and free-chat grounding.
nonisolated struct VocabularySense: Identifiable, Hashable, Sendable {
    let id: String
    let revision: Int
    let form: String
    let dictionaryWord: String
    let variants: [String]
    let glossIndonesian: String
    let register: VocabularyRegister
    let registerNote: String?
    let partOfSpeech: [String]
    let contextNote: String
    let exampleSentence: String
    let exampleTranslation: String
    let requires: [String]
    let reviewStatus: ContentReviewStatus
    let cafeReplayScene: CafeLesson.Scene?
    let practiceCard: GuidedPracticeCard?

    var normalizedForm: String {
        VocabularyCatalog.normalizeUtterance(form)
    }

    var allNormalizedForms: [String] {
        var result: [String] = [normalizedForm, VocabularyCatalog.normalizeUtterance(dictionaryWord)]
        result.append(contentsOf: variants.map(VocabularyCatalog.normalizeUtterance))
        var seen = Set<String>()
        return result.filter { !$0.isEmpty && seen.insert($0).inserted }
    }
}

nonisolated enum ReplyEvaluation: Equatable, Sendable {
    case matched(canonical: String)
    case knownContrast(explanation: String)
    case unrecognized
}

/// Single shared editorial catalog of Ngoko Arekan senses and phrases for the bundled course.
nonisolated enum VocabularyCatalog {
    static let catalogRevision = 1

    static let allSenses: [VocabularySense] = unit1Core + unit2Core + unit3Core + unit4Core + unit5Core + supportingSenses

    static let byId: [String: VocabularySense] = Dictionary(uniqueKeysWithValues: allSenses.map { ($0.id, $0) })

    static let coreSenseIds: [String] = (unit1Core + unit2Core + unit3Core + unit4Core + unit5Core).map(\.id)

    static var needsNativeReviewSenses: [VocabularySense] {
        allSenses.filter { $0.reviewStatus.needsReview }
    }

    /// Ambiguous dictionary words that must never be auto-mapped to a single sense during legacy migration.
    static let ambiguousLegacyWords: Set<String> = ["bakal", "bong"]

    private static let legacyLookupByNormalizedWord: [String: VocabularySense] = {
        var map: [String: VocabularySense] = [:]
        var collisions = Set<String>()
        for sense in allSenses {
            let keys = Set([
                normalizeUtterance(sense.dictionaryWord),
                normalizeUtterance(sense.form),
            ])
            for key in keys where !key.isEmpty {
                if ambiguousLegacyWords.contains(key) { continue }
                if map[key] != nil && map[key]?.id != sense.id {
                    collisions.insert(key)
                } else {
                    map[key] = sense
                }
            }
        }
        for key in collisions {
            map.removeValue(forKey: key)
        }
        return map
    }()

    /// Sorted longest-first so multi-word phrases like "matur nuwun" and "gak usah legi"
    /// win over shorter component words in chat lookup.
    static let multiWordSensesLongestFirst: [VocabularySense] = allSenses
        .filter { $0.normalizedForm.contains(" ") }
        .sorted { $0.normalizedForm.count > $1.normalizedForm.count }

    static func sense(for id: String) -> VocabularySense? {
        byId[id]
    }

    static func sense(matchingLegacyWord raw: String) -> VocabularySense? {
        let key = normalizeUtterance(raw)
        guard !key.isEmpty, !ambiguousLegacyWords.contains(key) else { return nil }
        return legacyLookupByNormalizedWord[key]
    }

    static func normalizeUtterance(_ text: String) -> String {
        let folded = text.precomposedStringWithCanonicalMapping.lowercased()
        let allowed = CharacterSet.alphanumerics.union(.whitespaces).union(CharacterSet(charactersIn: "-'"))
        let cleaned = folded.unicodeScalars.map { allowed.contains($0) ? Character($0) : Character(" ") }
        return String(cleaned)
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
    }

    /// Deterministic whole-utterance evaluator shared across Belajar and guided Ngobrol.
    /// Never uses substring matching so conflicting replies like "wis durung" or "gak wis" never pass.
    static func evaluateReply(
        _ input: String,
        acceptedReplies: [String],
        contrastReplies: [String: String] = [:]
    ) -> ReplyEvaluation {
        let normalized = normalizeUtterance(input)
        guard !normalized.isEmpty else { return .unrecognized }

        let acceptedSet = Set(acceptedReplies.map(normalizeUtterance).filter { !$0.isEmpty })
        if acceptedSet.contains(normalized) {
            return .matched(canonical: acceptedReplies.first ?? normalized)
        }

        for (contrast, explanation) in contrastReplies {
            if normalizeUtterance(contrast) == normalized {
                return .knownContrast(explanation: explanation)
            }
        }

        return .unrecognized
    }

    static func evaluateReply(_ input: String, for sense: VocabularySense) -> ReplyEvaluation {
        var accepted = sense.practiceCard?.acceptedReplies ?? []
        accepted.append(sense.form)
        accepted.append(contentsOf: sense.variants)
        var contrasts: [String: String] = [:]
        if sense.id == "ar.adv.durung" {
            contrasts["wis"] = "“Wis” berarti “sudah”. Untuk “belum”, jawab “Durung.”"
            contrasts["wes"] = "“Wes/wis” berarti “sudah”. Untuk “belum”, jawab “Durung.”"
        } else if sense.id == "ar.adv.wis" {
            contrasts["durung"] = "“Durung” berarti “belum”. Untuk “sudah”, jawab “Wis.”"
        } else if sense.id == "ar.phrase.gak_usah_legi" {
            contrasts["legi"] = "“Legi” berarti “manis”. Untuk menolak manis, jawab “Gak usah legi.”"
        }
        return evaluateReply(input, acceptedReplies: accepted, contrastReplies: contrasts)
    }

    /// Finds the longest multi-word phrase containing the tapped character offset in a chat message.
    static func longestPhraseMatch(in text: String, containingToken rawToken: String, tokenRange: NSRange? = nil) -> VocabularySense? {
        let normalizedText = normalizeUtterance(text)
        let normalizedToken = normalizeUtterance(rawToken)
        guard !normalizedToken.isEmpty else { return nil }

        for sense in multiWordSensesLongestFirst {
            for candidate in sense.allNormalizedForms where candidate.contains(" ") {
                let words = candidate.split(separator: " ").map(String.init)
                guard words.contains(normalizedToken) else { continue }
                if containsWholePhrase(normalizedText, phrase: candidate) {
                    if let tokenRange {
                        let nsText = text.lowercased() as NSString
                        let search = candidate.replacingOccurrences(of: "?", with: "")
                        var searchRange = NSRange(location: 0, length: nsText.length)
                        while searchRange.location < nsText.length {
                            let found = nsText.range(of: search, options: [.caseInsensitive, .diacriticInsensitive], range: searchRange)
                            if found.location == NSNotFound { break }
                            if NSIntersectionRange(found, tokenRange).length > 0 {
                                return sense
                            }
                            let nextLoc = found.location + max(1, found.length)
                            searchRange = NSRange(location: nextLoc, length: max(0, nsText.length - nextLoc))
                        }
                    } else {
                        return sense
                    }
                }
            }
        }
        return nil
    }

    private static func containsWholePhrase(_ normalizedText: String, phrase: String) -> Bool {
        let haystack = " \(normalizedText) "
        let needle = " \(phrase) "
        return haystack.contains(needle)
    }

    // MARK: - Unit 1 Core Catalog (15 required items — Ketemu Kanca, Wulan -> Bima)

    static let unit1Core: [VocabularySense] = [
        VocabularySense(
            id: "ar.greeting.piye_kabare",
            revision: 1,
            form: "Piye kabare?",
            dictionaryWord: "Piye kabare?",
            variants: ["piye kabare", "piye kabare rek", "piye kabarmu", "piye kabarmu rek"],
            glossIndonesian: "Apa kabar?",
            register: .ngoko,
            registerNote: "Sapaan akrab sehari-hari untuk teman sebaya.",
            partOfSpeech: ["ungkapan"],
            contextNote: "Menyapa teman saat baru bertemu.",
            exampleSentence: "Piye kabare, Rek?",
            exampleTranslation: "Apa kabar, teman?",
            requires: [],
            reviewStatus: .reviewed,
            cafeReplayScene: nil,
            practiceCard: GuidedPracticeCard(
                contextId: "ngobrol_u1_piye_kabare",
                partnerPersonaId: "char_wulan",
                settingLabel: "Bertemu Wulan di teras",
                partnerLine: "Halo! Suwe gak ketemu.",
                partnerTranslation: "Halo! Lama tidak bertemu.",
                goalIndonesian: "Tanyakan kabar Wulan dalam bahasa Jawa.",
                hint: "Gunakan ungkapan untuk “Apa kabar?”.",
                exampleReply: "Piye kabare?",
                acceptedReplies: ["Piye kabare?", "Piye kabare", "Piye kabare, Rek?", "Piye kabarmu?", "Piye kabare Mbak?", "Piye kabare Mbak Wulan?"],
                fallbackExplanation: "“Piye kabare?” adalah cara akrab menanyakan “Apa kabar?” dalam Ngoko Arekan.",
                comprehensionContextId: "retry_comp_piye_kabare",
                comprehensionLine: "Bima menyapamu: “Piye kabare?”",
                comprehensionQuestion: "Apa maksud Bima?",
                comprehensionOptions: [
                    GuidedPracticeOption(text: "Menanyakan kabarmu", correct: true),
                    GuidedPracticeOption(text: "Menanyakan kamu sudah makan", correct: false),
                    GuidedPracticeOption(text: "Mengajak pulang", correct: false),
                ],
                accessibleReplyChoices: ["Piye kabare?", "Apik.", "Durung."]
            )
        ),
        VocabularySense(
            id: "ar.adj.apik",
            revision: 1,
            form: "apik",
            dictionaryWord: "apik",
            variants: ["apik", "apik rek", "kabarku apik", "aku apik", "apik awakmu"],
            glossIndonesian: "baik, bagus",
            register: .ngoko,
            registerNote: nil,
            partOfSpeech: ["kata sifat"],
            contextNote: "Menjawab bahwa kabarmu baik atau memuji sesuatu.",
            exampleSentence: "Apik. Awakmu?",
            exampleTranslation: "Baik. Kamu?",
            requires: [],
            reviewStatus: .reviewed,
            cafeReplayScene: nil,
            practiceCard: GuidedPracticeCard(
                contextId: "ngobrol_u1_apik",
                partnerPersonaId: "char_wulan",
                settingLabel: "Mengobrol dengan Wulan",
                partnerLine: "Piye kabare?",
                partnerTranslation: "Apa kabar?",
                goalIndonesian: "Jawab dalam bahasa Jawa bahwa kabarmu baik.",
                hint: "Satu kata untuk “baik”.",
                exampleReply: "Apik.",
                acceptedReplies: ["Apik", "Apik.", "Apik rek", "Kabarku apik", "Aku apik", "Apik, awakmu?", "Apik. Awakmu?"],
                fallbackExplanation: "“Apik” berarti “baik” atau “bagus”.",
                comprehensionContextId: "retry_comp_apik",
                comprehensionLine: "Kamu bertanya “Piye kabare?”, lalu Bima menjawab: “Apik.”",
                comprehensionQuestion: "Bagaimana kabar Bima?",
                comprehensionOptions: [
                    GuidedPracticeOption(text: "Baik", correct: true),
                    GuidedPracticeOption(text: "Lelah", correct: false),
                    GuidedPracticeOption(text: "Lapar", correct: false),
                ],
                accessibleReplyChoices: ["Apik.", "Kesel.", "Luwe."]
            )
        ),
        VocabularySense(
            id: "ar.pron.awakmu",
            revision: 1,
            form: "awakmu",
            dictionaryWord: "awakmu",
            variants: ["awakmu", "awakmu piye", "piye awakmu", "kowe", "koen"],
            glossIndonesian: "kamu",
            register: .ngoko,
            registerNote: "Ngoko akrab dan ramah di Surabaya–Sidoarjo; lebih halus daripada “koen” bagi pemula.",
            partOfSpeech: ["kata ganti"],
            contextNote: "Menanyakan balik kabar atau keadaan lawan bicara.",
            exampleSentence: "Apik. Awakmu?",
            exampleTranslation: "Baik. Kamu?",
            requires: ["ar.adj.apik"],
            reviewStatus: .reviewed,
            cafeReplayScene: nil,
            practiceCard: GuidedPracticeCard(
                contextId: "ngobrol_u1_awakmu",
                partnerPersonaId: "char_wulan",
                settingLabel: "Menanya balik Wulan",
                partnerLine: "Kabarmu apik ta?",
                partnerTranslation: "Kabarmu baik ya?",
                goalIndonesian: "Tanyakan balik “Kamu?” dalam bahasa Jawa.",
                hint: "Gunakan kata ganti “kamu” yang ramah.",
                exampleReply: "Awakmu?",
                acceptedReplies: ["Awakmu?", "Awakmu", "Apik, awakmu?", "Apik. Awakmu?", "Awakmu piye?"],
                fallbackExplanation: "“Awakmu” berarti “kamu” dan aman dipakai menyapa teman di Arekan.",
                comprehensionContextId: "retry_comp_awakmu",
                comprehensionLine: "Wulan menjawab: “Apik. Awakmu?”",
                comprehensionQuestion: "Apa yang ditanyakan Wulan di akhir kalimat?",
                comprehensionOptions: [
                    GuidedPracticeOption(text: "Menanyakan balik kabar kamu", correct: true),
                    GuidedPracticeOption(text: "Menanyakan arah rumah", correct: false),
                    GuidedPracticeOption(text: "Mengatakan dia capek", correct: false),
                ],
                accessibleReplyChoices: ["Awakmu?", "Aku.", "Wis."]
            )
        ),
        VocabularySense(
            id: "ar.pron.aku",
            revision: 1,
            form: "aku",
            dictionaryWord: "aku",
            variants: ["aku", "aku apik", "aku luwe", "aku kesel"],
            glossIndonesian: "saya, aku",
            register: .ngoko,
            registerNote: "Kata ganti orang pertama dalam Ngoko.",
            partOfSpeech: ["kata ganti"],
            contextNote: "Menceritakan keadaan diri sendiri.",
            exampleSentence: "Aku kesel.",
            exampleTranslation: "Aku capek.",
            requires: [],
            reviewStatus: .reviewed,
            cafeReplayScene: nil,
            practiceCard: GuidedPracticeCard(
                contextId: "ngobrol_u1_aku",
                partnerPersonaId: "char_wulan",
                settingLabel: "Cerita keadaan ke Wulan",
                partnerLine: "Sapa sing lagi luwe?",
                partnerTranslation: "Siapa yang sedang lapar?",
                goalIndonesian: "Jawab “Saya” (atau “Saya lapar”) dalam bahasa Jawa.",
                hint: "Gunakan kata ganti orang pertama “aku”.",
                exampleReply: "Aku.",
                acceptedReplies: ["Aku", "Aku.", "Aku luwe", "Aku luwe."],
                fallbackExplanation: "“Aku” berarti “saya” dalam Ngoko.",
                comprehensionContextId: "retry_comp_aku",
                comprehensionLine: "Bima berkata: “Aku kesel.”",
                comprehensionQuestion: "Siapa yang merasa capek?",
                comprehensionOptions: [
                    GuidedPracticeOption(text: "Bima sendiri", correct: true),
                    GuidedPracticeOption(text: "Kamu", correct: false),
                    GuidedPracticeOption(text: "Wulan", correct: false),
                ],
                accessibleReplyChoices: ["Aku.", "Awakmu.", "Banyu."]
            )
        ),
        VocabularySense(
            id: "ar.adj.kesel",
            revision: 1,
            form: "kesel",
            dictionaryWord: "kesel",
            variants: ["kesel", "aku kesel", "kesel pol"],
            glossIndonesian: "capek, lelah",
            register: .ngoko,
            registerNote: nil,
            partOfSpeech: ["kata sifat"],
            contextNote: "Mengungkapkan rasa lelah setelah beraktivitas.",
            exampleSentence: "Aku kesel banget.",
            exampleTranslation: "Aku capek sekali.",
            requires: ["ar.pron.aku"],
            reviewStatus: .reviewed,
            cafeReplayScene: nil,
            practiceCard: GuidedPracticeCard(
                contextId: "ngobrol_u1_kesel",
                partnerPersonaId: "char_wulan",
                settingLabel: "Pulang kerja bersama Wulan",
                partnerLine: "Piye awakmu saiki?",
                partnerTranslation: "Bagaimana keadaanmu sekarang?",
                goalIndonesian: "Jawab dalam bahasa Jawa bahwa kamu capek.",
                hint: "Satu kata untuk “capek/lelah”.",
                exampleReply: "Kesel.",
                acceptedReplies: ["Kesel", "Kesel.", "Aku kesel", "Aku kesel.", "Kesel pol"],
                fallbackExplanation: "“Kesel” berarti “capek” atau “lelah”.",
                comprehensionContextId: "retry_comp_kesel",
                comprehensionLine: "Bima berkata setelah jalan jauh: “Aku kesel.”",
                comprehensionQuestion: "Bagaimana perasaan Bima?",
                comprehensionOptions: [
                    GuidedPracticeOption(text: "Capek / lelah", correct: true),
                    GuidedPracticeOption(text: "Sangat lapar", correct: false),
                    GuidedPracticeOption(text: "Sudah kenyang", correct: false),
                ],
                accessibleReplyChoices: ["Aku kesel.", "Aku luwe.", "Apik."]
            )
        ),
        VocabularySense(
            id: "ar.adj.luwe",
            revision: 1,
            form: "luwe",
            dictionaryWord: "luwe",
            variants: ["luwe", "aku luwe", "luwe pol"],
            glossIndonesian: "lapar",
            register: .ngoko,
            registerNote: nil,
            partOfSpeech: ["kata sifat"],
            contextNote: "Mengungkapkan rasa lapar.",
            exampleSentence: "Aku luwe, ayo mangan.",
            exampleTranslation: "Aku lapar, ayo makan.",
            requires: ["ar.pron.aku"],
            reviewStatus: .reviewed,
            cafeReplayScene: nil,
            practiceCard: GuidedPracticeCard(
                contextId: "ngobrol_u1_luwe",
                partnerPersonaId: "char_bima",
                settingLabel: "Menjelang makan siang bersama Bima",
                partnerLine: "Piye, awakmu kesel ta?",
                partnerTranslation: "Bagaimana, kamu capek ya?",
                goalIndonesian: "Katakan dalam bahasa Jawa bahwa kamu lapar.",
                hint: "Kata untuk “lapar” dalam bahasa Jawa.",
                exampleReply: "Aku luwe.",
                acceptedReplies: ["Luwe", "Luwe.", "Aku luwe", "Aku luwe.", "Luwe pol"],
                fallbackExplanation: "“Luwe” berarti “lapar”.",
                comprehensionContextId: "retry_comp_luwe",
                comprehensionLine: "Wulan berkata: “Aku luwe.”",
                comprehensionQuestion: "Apa yang dirasakan Wulan?",
                comprehensionOptions: [
                    GuidedPracticeOption(text: "Lapar", correct: true),
                    GuidedPracticeOption(text: "Capek", correct: false),
                    GuidedPracticeOption(text: "Haus", correct: false),
                ],
                accessibleReplyChoices: ["Aku luwe.", "Aku kesel.", "Wis."]
            )
        ),
        VocabularySense(
            id: "ar.verb.mangan",
            revision: 1,
            form: "mangan",
            dictionaryWord: "mangan",
            variants: ["mangan", "wis mangan", "durung mangan", "aku mangan", "ayo mangan"],
            glossIndonesian: "makan",
            register: .ngoko,
            registerNote: "Ngoko untuk teman sebaya atau diri sendiri; untuk orang lebih tua di Krama memakai “dhahar”.",
            partOfSpeech: ["kata kerja"],
            contextNote: "Menanyakan atau membicarakan makan bersama teman.",
            exampleSentence: "Awakmu wis mangan?",
            exampleTranslation: "Kamu sudah makan?",
            requires: [],
            reviewStatus: .reviewed,
            cafeReplayScene: nil,
            practiceCard: GuidedPracticeCard(
                contextId: "ngobrol_u1_mangan",
                partnerPersonaId: "char_bima",
                settingLabel: "Siang hari bersama Bima",
                partnerLine: "Aku luwe banget, Rek.",
                partnerTranslation: "Aku lapar sekali, teman.",
                goalIndonesian: "Tanyakan “Sudah makan?” (atau sebut kata “makan”) dalam bahasa Jawa.",
                hint: "Kata kerja untuk “makan” adalah “mangan”.",
                exampleReply: "Wis mangan?",
                acceptedReplies: ["Mangan", "Wis mangan?", "Wis mangan", "Awakmu wis mangan?", "Ayo mangan", "Durung mangan"],
                fallbackExplanation: "“Mangan” berarti “makan”. “Wis mangan?” berarti “Sudah makan?”",
                comprehensionContextId: "retry_comp_mangan",
                comprehensionLine: "Wulan bertanya: “Wis mangan?”",
                comprehensionQuestion: "Apa yang ditanyakan Wulan?",
                comprehensionOptions: [
                    GuidedPracticeOption(text: "Apakah kamu sudah makan?", correct: true),
                    GuidedPracticeOption(text: "Apakah kamu sudah minum?", correct: false),
                    GuidedPracticeOption(text: "Apakah kamu mau pulang?", correct: false),
                ],
                accessibleReplyChoices: ["Wis mangan?", "Wis ngombe?", "Gelem banyu?"]
            )
        ),
        VocabularySense(
            id: "ar.adv.wis",
            revision: 1,
            form: "wis",
            dictionaryWord: "wis",
            variants: ["wis", "wes", "aku wis", "wis mangan", "wis ngombe", "aku wis mangan", "aku wis ngombe"],
            glossIndonesian: "sudah",
            register: .ngoko,
            registerNote: "Ejaan lisan Arekan sering muncul juga sebagai “wes”.",
            partOfSpeech: ["kata keterangan"],
            contextNote: "Menyatakan sesuatu sudah dilakukan.",
            exampleSentence: "Wis mangan.",
            exampleTranslation: "Sudah makan.",
            requires: [],
            reviewStatus: .reviewed,
            cafeReplayScene: .already,
            practiceCard: GuidedPracticeCard(
                contextId: "ngobrol_u1_wis",
                partnerPersonaId: "char_bima",
                settingLabel: "Di warung bersama Bima",
                partnerLine: "Wis mangan?",
                partnerTranslation: "Sudah makan?",
                goalIndonesian: "Jawab dalam bahasa Jawa bahwa kamu sudah makan.",
                hint: "Satu kata untuk “sudah”.",
                exampleReply: "Wis.",
                acceptedReplies: ["Wis", "Wis.", "Wes", "Wes.", "Aku wis", "Wis mangan", "Wes mangan", "Aku wis mangan", "Wis ngombe", "Aku wis ngombe"],
                fallbackExplanation: "“Wis” (atau “wes”) berarti “sudah”.",
                comprehensionContextId: "retry_comp_wis",
                comprehensionLine: "Kamu bertanya “Wis mangan?”, lalu Wulan menjawab tanpa ragu: “Wis.”",
                comprehensionQuestion: "Apa maksud Wulan?",
                comprehensionOptions: [
                    GuidedPracticeOption(text: "Sudah makan", correct: true),
                    GuidedPracticeOption(text: "Belum makan", correct: false),
                    GuidedPracticeOption(text: "Tidak mau makan", correct: false),
                ],
                accessibleReplyChoices: ["Wis.", "Durung.", "Luwe."]
            )
        ),
        VocabularySense(
            id: "ar.adv.durung",
            revision: 1,
            form: "durung",
            dictionaryWord: "durung",
            variants: ["durung", "aku durung", "durung mangan", "durung ngombe", "aku durung mangan", "aku durung ngombe"],
            glossIndonesian: "belum",
            register: .ngoko,
            registerNote: nil,
            partOfSpeech: ["kata keterangan"],
            contextNote: "Menyatakan sesuatu belum dilakukan.",
            exampleSentence: "Durung ngombe.",
            exampleTranslation: "Belum minum.",
            requires: [],
            reviewStatus: .reviewed,
            cafeReplayScene: .notYet,
            practiceCard: GuidedPracticeCard(
                contextId: "ngobrol_u1_durung",
                partnerPersonaId: "char_bima",
                settingLabel: "Di warung bersama Bima",
                partnerLine: "Wis ngombe?",
                partnerTranslation: "Sudah minum?",
                goalIndonesian: "Jawab dalam bahasa Jawa bahwa kamu belum minum. Satu kata saja cukup.",
                hint: "Lawan dari “wis” (sudah).",
                exampleReply: "Durung.",
                acceptedReplies: ["Durung", "Durung.", "Aku durung", "Durung ngombe", "Aku durung ngombe", "Durung mangan", "Aku durung mangan"],
                fallbackExplanation: "“Durung” berarti “belum”.",
                comprehensionContextId: "retry_comp_durung",
                comprehensionLine: "Kamu bertanya “Wis mangan?”, lalu Wulan menjawab: “Durung.”",
                comprehensionQuestion: "Apa maksud Wulan?",
                comprehensionOptions: [
                    GuidedPracticeOption(text: "Belum makan", correct: true),
                    GuidedPracticeOption(text: "Sudah makan", correct: false),
                    GuidedPracticeOption(text: "Tidak mau makan", correct: false),
                ],
                accessibleReplyChoices: ["Durung.", "Wis.", "Gelem."]
            )
        ),
        VocabularySense(
            id: "ar.verb.ngombe",
            revision: 1,
            form: "ngombe",
            dictionaryWord: "ngombe",
            variants: ["ngombe", "wis ngombe", "durung ngombe", "aku ngombe", "gelem ngombe"],
            glossIndonesian: "minum",
            register: .ngoko,
            registerNote: nil,
            partOfSpeech: ["kata kerja"],
            contextNote: "Menanyakan atau membicarakan minum.",
            exampleSentence: "Wis ngombe?",
            exampleTranslation: "Sudah minum?",
            requires: [],
            reviewStatus: .reviewed,
            cafeReplayScene: .already,
            practiceCard: GuidedPracticeCard(
                contextId: "ngobrol_u1_ngombe",
                partnerPersonaId: "char_wulan",
                settingLabel: "Istirahat siang bersama Wulan",
                partnerLine: "Aku kesel mari mlaku-mlaku.",
                partnerTranslation: "Aku capek habis jalan-jalan.",
                goalIndonesian: "Tanyakan “Sudah minum?” dalam bahasa Jawa.",
                hint: "Gabungkan “wis” dan kata untuk “minum”.",
                exampleReply: "Wis ngombe?",
                acceptedReplies: ["Ngombe", "Wis ngombe?", "Wis ngombe", "Awakmu wis ngombe?", "Gelem ngombe?"],
                fallbackExplanation: "“Ngombe” berarti “minum”. “Wis ngombe?” berarti “Sudah minum?”",
                comprehensionContextId: "retry_comp_ngombe",
                comprehensionLine: "Bima bertanya di meja warung: “Awakmu wis ngombe?”",
                comprehensionQuestion: "Apa yang ditanyakan Bima?",
                comprehensionOptions: [
                    GuidedPracticeOption(text: "Apakah kamu sudah minum?", correct: true),
                    GuidedPracticeOption(text: "Apakah kamu sudah makan?", correct: false),
                    GuidedPracticeOption(text: "Apakah kamu capek?", correct: false),
                ],
                accessibleReplyChoices: ["Wis ngombe?", "Wis mangan?", "Piye kabare?"]
            )
        ),
        VocabularySense(
            id: "ar.noun.banyu",
            revision: 1,
            form: "banyu",
            dictionaryWord: "banyu",
            variants: ["banyu", "pesen banyu", "gelem banyu", "banyu siji"],
            glossIndonesian: "air",
            register: .ngoko,
            registerNote: nil,
            partOfSpeech: ["kata benda"],
            contextNote: "Menawarkan atau meminta air minum.",
            exampleSentence: "Gelem banyu?",
            exampleTranslation: "Mau air?",
            requires: [],
            reviewStatus: .reviewed,
            cafeReplayScene: nil,
            practiceCard: GuidedPracticeCard(
                contextId: "ngobrol_u1_banyu",
                partnerPersonaId: "char_bima",
                settingLabel: "Di warung bersama Bima",
                partnerLine: "Arep ngombe opo?",
                partnerTranslation: "Mau minum apa?",
                goalIndonesian: "Katakan kamu mau memesan “air” dalam bahasa Jawa.",
                hint: "Kata untuk “air” dalam bahasa Jawa.",
                exampleReply: "Banyu.",
                acceptedReplies: ["Banyu", "Banyu.", "Banyu siji", "Pesen banyu", "Pesen banyu siji", "Aku gelem banyu"],
                fallbackExplanation: "“Banyu” berarti “air”.",
                comprehensionContextId: "retry_comp_banyu",
                comprehensionLine: "Bima menawarkan: “Gelem banyu?”",
                comprehensionQuestion: "Bima menawarkan apa?",
                comprehensionOptions: [
                    GuidedPracticeOption(text: "Air", correct: true),
                    GuidedPracticeOption(text: "Kopi manis", correct: false),
                    GuidedPracticeOption(text: "Makanan", correct: false),
                ],
                accessibleReplyChoices: ["Banyu.", "Mangan.", "Siji."]
            )
        ),
        VocabularySense(
            id: "ar.verb.gelem",
            revision: 1,
            form: "gelem",
            dictionaryWord: "gelem",
            variants: ["gelem", "aku gelem", "gelem banyu", "gelem mangan"],
            glossIndonesian: "mau",
            register: .ngoko,
            registerNote: nil,
            partOfSpeech: ["kata kerja"],
            contextNote: "Menerima tawaran atau menanyakan kesediaan teman.",
            exampleSentence: "Gelem banyu?",
            exampleTranslation: "Mau air?",
            requires: [],
            reviewStatus: .reviewed,
            cafeReplayScene: nil,
            practiceCard: GuidedPracticeCard(
                contextId: "ngobrol_u1_gelem",
                partnerPersonaId: "char_wulan",
                settingLabel: "Di kafe bersama Wulan",
                partnerLine: "Gelem banyu?",
                partnerTranslation: "Mau air?",
                goalIndonesian: "Jawab dalam bahasa Jawa bahwa kamu mau.",
                hint: "Satu kata untuk “mau”.",
                exampleReply: "Gelem.",
                acceptedReplies: ["Gelem", "Gelem.", "Aku gelem", "Gelem banyu", "Aku gelem banyu"],
                fallbackExplanation: "“Gelem” berarti “mau” saat menanggapi tawaran.",
                comprehensionContextId: "retry_comp_gelem",
                comprehensionLine: "Kamu bertanya “Gelem banyu?”, lalu Bima menjawab: “Gelem.”",
                comprehensionQuestion: "Apa maksud Bima?",
                comprehensionOptions: [
                    GuidedPracticeOption(text: "Bima mau air", correct: true),
                    GuidedPracticeOption(text: "Bima sudah minum", correct: false),
                    GuidedPracticeOption(text: "Bima belum lapar", correct: false),
                ],
                accessibleReplyChoices: ["Gelem.", "Durung.", "Kesel."]
            )
        ),
        VocabularySense(
            id: "ar.verb.pesen",
            revision: 1,
            form: "pesen",
            dictionaryWord: "pesen",
            variants: ["pesen", "pesen banyu", "pesen siji", "pesen banyu siji", "aku pesen"],
            glossIndonesian: "pesan, memesan",
            register: .ngoko,
            registerNote: nil,
            partOfSpeech: ["kata kerja"],
            contextNote: "Memesan minuman atau makanan di warung.",
            exampleSentence: "Pesen banyu siji.",
            exampleTranslation: "Pesan air satu.",
            requires: ["ar.noun.banyu", "ar.num.siji"],
            reviewStatus: .reviewed,
            cafeReplayScene: nil,
            practiceCard: GuidedPracticeCard(
                contextId: "ngobrol_u1_pesen",
                partnerPersonaId: "char_bima",
                settingLabel: "Di meja warung bersama Bima",
                partnerLine: "Wis siap pesen minuman?",
                partnerTranslation: "Sudah siap pesan minuman?",
                goalIndonesian: "Katakan “Pesan air satu” dalam bahasa Jawa.",
                hint: "Mulai dengan kata kerja “pesen”.",
                exampleReply: "Pesen banyu siji.",
                acceptedReplies: ["Pesen", "Pesen.", "Pesen banyu", "Pesen banyu siji", "Aku pesen banyu siji", "Pesen siji"],
                fallbackExplanation: "“Pesen” berarti “pesan / memesan”.",
                comprehensionContextId: "retry_comp_pesen",
                comprehensionLine: "Wulan berkata di warung: “Aku pesen banyu siji.”",
                comprehensionQuestion: "Apa yang dilakukan Wulan?",
                comprehensionOptions: [
                    GuidedPracticeOption(text: "Memesan satu air", correct: true),
                    GuidedPracticeOption(text: "Menanyakan kabar", correct: false),
                    GuidedPracticeOption(text: "Mengatakan sudah makan", correct: false),
                ],
                accessibleReplyChoices: ["Pesen banyu siji.", "Wis ngombe.", "Aku kesel."]
            )
        ),
        VocabularySense(
            id: "ar.num.siji",
            revision: 1,
            form: "siji",
            dictionaryWord: "siji",
            variants: ["siji", "banyu siji", "pesen siji", "pesen banyu siji"],
            glossIndonesian: "satu",
            register: .ngoko,
            registerNote: nil,
            partOfSpeech: ["kata bilangan"],
            contextNote: "Menyebutkan jumlah satu saat memesan.",
            exampleSentence: "Pesen banyu siji.",
            exampleTranslation: "Pesan air satu.",
            requires: [],
            reviewStatus: .reviewed,
            cafeReplayScene: nil,
            practiceCard: GuidedPracticeCard(
                contextId: "ngobrol_u1_siji",
                partnerPersonaId: "char_bima",
                settingLabel: "Memesan minuman bersama Bima",
                partnerLine: "Pesen banyu pira?",
                partnerTranslation: "Pesan air berapa?",
                goalIndonesian: "Jawab “Satu” dalam bahasa Jawa.",
                hint: "Bilangan “satu” dalam bahasa Jawa.",
                exampleReply: "Siji.",
                acceptedReplies: ["Siji", "Siji.", "Banyu siji", "Pesen siji", "Pesen banyu siji"],
                fallbackExplanation: "“Siji” berarti “satu”.",
                comprehensionContextId: "retry_comp_siji",
                comprehensionLine: "Bima berkata ke penjual: “Pesen banyu siji.”",
                comprehensionQuestion: "Berapa air yang dipesan Bima?",
                comprehensionOptions: [
                    GuidedPracticeOption(text: "Satu", correct: true),
                    GuidedPracticeOption(text: "Dua", correct: false),
                    GuidedPracticeOption(text: "Tiga", correct: false),
                ],
                accessibleReplyChoices: ["Siji.", "Banyu.", "Gelem."]
            )
        ),
        VocabularySense(
            id: "ar.phrase.gak_usah_legi",
            revision: 1,
            form: "gak usah legi",
            dictionaryWord: "gak usah legi",
            variants: ["gak usah legi", "ga usah legi", "gak usah legi-legi", "ga usah legi-legi"],
            glossIndonesian: "tidak usah manis",
            register: .ngoko,
            registerNote: "Ungkapan sangat khas Arekan saat memesan teh/kopi di warung.",
            partOfSpeech: ["ungkapan"],
            contextNote: "Meminta minuman tidak pakai gula atau tidak manis.",
            exampleSentence: "Pesen siji, gak usah legi.",
            exampleTranslation: "Pesan satu, tidak usah manis.",
            requires: [],
            reviewStatus: .needsNativeReview(reason: "Frasa utuh “gak usah legi” belum muncul langsung di korpus v3 (0 hit); verifikasi variasi “gak usah legi” vs “ga usah legi-legi” dengan penutur asli."),
            cafeReplayScene: nil,
            practiceCard: GuidedPracticeCard(
                contextId: "ngobrol_u1_gak_usah_legi",
                partnerPersonaId: "char_bima",
                settingLabel: "Koreksi pesanan bersama Bima",
                partnerLine: "Minumanmu digawe manis ta?",
                partnerTranslation: "Minumanmu dibuat manis ya?",
                goalIndonesian: "Jawab dalam bahasa Jawa: “Tidak usah manis.”",
                hint: "Gunakan ungkapan tiga kata: “gak usah …”",
                exampleReply: "Gak usah legi.",
                acceptedReplies: ["Gak usah legi", "Gak usah legi.", "Ga usah legi", "Gak usah legi-legi", "Ga usah legi-legi"],
                fallbackExplanation: "“Gak usah legi” berarti “tidak usah manis”.",
                comprehensionContextId: "retry_comp_gak_usah_legi",
                comprehensionLine: "Wulan berkata saat memesan: “Pesen siji, gak usah legi.”",
                comprehensionQuestion: "Minuman seperti apa yang diinginkan Wulan?",
                comprehensionOptions: [
                    GuidedPracticeOption(text: "Tidak usah manis", correct: true),
                    GuidedPracticeOption(text: "Sangat manis", correct: false),
                    GuidedPracticeOption(text: "Dua gelas air", correct: false),
                ],
                accessibleReplyChoices: ["Gak usah legi.", "Gelem banyu.", "Wis ngombe."]
            )
        ),
    ]

    // MARK: - Unit 2 Core Catalog (9 required items — Anggota Kulawarga, Bima -> Cak Rudi)

    static let unit2Core: [VocabularySense] = [
        VocabularySense(
            id: "ar.noun.omah",
            revision: 1,
            form: "omah",
            dictionaryWord: "omah",
            variants: ["omah", "omahku", "nang omah"],
            glossIndonesian: "rumah",
            register: .ngoko,
            registerNote: "Bentuk posesif “omahku” berarti “rumahku”.",
            partOfSpeech: ["kata benda"],
            contextNote: "Menyebutkan rumah atau tempat tinggal.",
            exampleSentence: "Omahku cedhak warung.",
            exampleTranslation: "Rumahku dekat warung.",
            requires: [],
            reviewStatus: .reviewed,
            cafeReplayScene: nil,
            practiceCard: GuidedPracticeCard(
                contextId: "ngobrol_u2_omah",
                partnerPersonaId: "char_bima",
                settingLabel: "Ngobrol soal rumah bersama Bima",
                partnerLine: "Awakmu saiki nang ndi?",
                partnerTranslation: "Kamu sekarang di mana?",
                goalIndonesian: "Jawab bahwa kamu di “rumah” dalam bahasa Jawa.",
                hint: "Kata untuk “rumah” adalah “omah”.",
                exampleReply: "Nang omah.",
                acceptedReplies: ["Omah", "Omah.", "Nang omah", "Nang omah.", "Omahku", "Aku nang omah"],
                fallbackExplanation: "“Omah” berarti “rumah”. “Omahku” berarti “rumahku”.",
                comprehensionContextId: "retry_comp_omah",
                comprehensionLine: "Bima berkata: “Omahku cedhak warung.”",
                comprehensionQuestion: "Apa yang dekat warung?",
                comprehensionOptions: [
                    GuidedPracticeOption(text: "Rumah Bima", correct: true),
                    GuidedPracticeOption(text: "Adik Bima", correct: false),
                    GuidedPracticeOption(text: "Teman Bima", correct: false),
                ],
                accessibleReplyChoices: ["Nang omah.", "Kanca.", "Cedhak."]
            )
        ),
        VocabularySense(
            id: "ar.noun.kanca",
            revision: 1,
            form: "kanca",
            dictionaryWord: "kanca",
            variants: ["kanca", "konco", "kancaku", "koncoku"],
            glossIndonesian: "teman",
            register: .ngoko,
            registerNote: "Ejaan resmi “kanca” sering dilafalkan dan ditulis “konco” di Surabaya.",
            partOfSpeech: ["kata benda"],
            contextNote: "Mengenalkan teman kepada orang lain.",
            exampleSentence: "Bima iki kanca kuliahku.",
            exampleTranslation: "Bima ini teman kuliahku.",
            requires: [],
            reviewStatus: .needsNativeReview(reason: "Di korpus v3 ejaan lisan “konco” (53 hit) jauh lebih sering daripada “kanca” (8 hit); tinjau preferensi ejaan pemula."),
            cafeReplayScene: nil,
            practiceCard: GuidedPracticeCard(
                contextId: "ngobrol_u2_kanca",
                partnerPersonaId: "char_bima",
                settingLabel: "Mengenalkan teman bersama Bima",
                partnerLine: "Wulan iku sapa?",
                partnerTranslation: "Wulan itu siapa?",
                goalIndonesian: "Jawab dalam bahasa Jawa bahwa Wulan adalah “teman”.",
                hint: "Kata untuk “teman” dalam bahasa Jawa.",
                exampleReply: "Kanca.",
                acceptedReplies: ["Kanca", "Kanca.", "Konco", "Konco.", "Kancaku", "Koncoku"],
                fallbackExplanation: "“Kanca” (lisan: “konco”) berarti “teman”.",
                comprehensionContextId: "retry_comp_kanca",
                comprehensionLine: "Cak Rudi berkata: “Bima iku kanca apik.”",
                comprehensionQuestion: "Apa arti “kanca” pada kalimat itu?",
                comprehensionOptions: [
                    GuidedPracticeOption(text: "Teman", correct: true),
                    GuidedPracticeOption(text: "Rumah", correct: false),
                    GuidedPracticeOption(text: "Ayah", correct: false),
                ],
                accessibleReplyChoices: ["Kanca.", "Adhi.", "Bapak."]
            )
        ),
        VocabularySense(
            id: "ar.noun.adhi",
            revision: 1,
            form: "adhi",
            dictionaryWord: "adhi",
            variants: ["adhi", "adhiku", "adik", "adikku"],
            glossIndonesian: "adik",
            register: .ngoko,
            registerNote: "Ejaan baku Jawa memakai “dh” (adhi); bentuk harian “adik” juga umum.",
            partOfSpeech: ["kata benda"],
            contextNote: "Menyebutkan saudara yang lebih muda.",
            exampleSentence: "Iki adhiku nang omah.",
            exampleTranslation: "Ini adikku di rumah.",
            requires: [],
            reviewStatus: .needsNativeReview(reason: "Bentuk “adhi” 0 hit di v3 dan sebelumnya disalahartikan model v3 sebagai “dia”; pastikan latihan memakai jalur offline terverifikasi."),
            cafeReplayScene: nil,
            practiceCard: GuidedPracticeCard(
                contextId: "ngobrol_u2_adhi",
                partnerPersonaId: "char_bima",
                settingLabel: "Foto keluarga Bima",
                partnerLine: "Sing paling cilik nang foto iki sapa?",
                partnerTranslation: "Yang paling kecil di foto ini siapa?",
                goalIndonesian: "Jawab “Adik” dalam bahasa Jawa.",
                hint: "Kata untuk “adik” dalam bahasa Jawa (ejaan baku memakai dh).",
                exampleReply: "Adhi.",
                acceptedReplies: ["Adhi", "Adhi.", "Adhiku", "Adik", "Adikku"],
                fallbackExplanation: "“Adhi” berarti “adik”.",
                comprehensionContextId: "retry_comp_adhi",
                comprehensionLine: "Bima menunjuk foto: “Iki adhiku.”",
                comprehensionQuestion: "Siapa yang ditunjuk Bima?",
                comprehensionOptions: [
                    GuidedPracticeOption(text: "Adiknya", correct: true),
                    GuidedPracticeOption(text: "Ibunya", correct: false),
                    GuidedPracticeOption(text: "Kakaknya", correct: false),
                ],
                accessibleReplyChoices: ["Adhi.", "Bapak.", "Ibu."]
            )
        ),
        VocabularySense(
            id: "ar.noun.mas",
            revision: 1,
            form: "mas",
            dictionaryWord: "mas",
            variants: ["mas", "mas bima"],
            glossIndonesian: "kakak laki-laki",
            register: .ngoko,
            registerNote: "Sapaan sopan dan umum untuk kakak laki-laki di seluruh Jawa.",
            partOfSpeech: ["kata sapaan"],
            contextNote: "Memanggil kakak laki-laki atau laki-laki lebih tua.",
            exampleSentence: "Mas, wis mangan?",
            exampleTranslation: "Kak, sudah makan?",
            requires: [],
            reviewStatus: .reviewed,
            cafeReplayScene: nil,
            practiceCard: GuidedPracticeCard(
                contextId: "ngobrol_u2_mas",
                partnerPersonaId: "char_bima",
                settingLabel: "Menyapa kakak laki-laki bersama Bima",
                partnerLine: "Nek nyeluk kakak lanang sing umum nang Jawa opo?",
                partnerTranslation: "Kalau memanggil kakak laki-laki yang umum di Jawa apa?",
                goalIndonesian: "Sebutkan sapaan umum untuk kakak laki-laki dalam bahasa Jawa.",
                hint: "Satu kata pendek: “Mas”.",
                exampleReply: "Mas.",
                acceptedReplies: ["Mas", "Mas.", "Mas Bima"],
                fallbackExplanation: "“Mas” adalah sapaan umum untuk kakak laki-laki.",
                comprehensionContextId: "retry_comp_mas",
                comprehensionLine: "Wulan berkata: “Mas, omahku cedhak kene.”",
                comprehensionQuestion: "Kepada siapa Wulan berbicara?",
                comprehensionOptions: [
                    GuidedPracticeOption(text: "Kakak laki-laki", correct: true),
                    GuidedPracticeOption(text: "Adik", correct: false),
                    GuidedPracticeOption(text: "Ibu", correct: false),
                ],
                accessibleReplyChoices: ["Mas.", "Ibu.", "Adhi."]
            )
        ),
        VocabularySense(
            id: "ar.noun.cak",
            revision: 1,
            form: "cak",
            dictionaryWord: "cak",
            variants: ["cak", "cak rudi"],
            glossIndonesian: "kakak laki-laki (khas Surabaya)",
            register: .ngoko,
            registerNote: "Sapaan akrab khas Surabaya & Sidoarjo untuk kakak laki-laki atau penjual warung.",
            partOfSpeech: ["kata sapaan"],
            contextNote: "Menyapa Cak Rudi atau kakak laki-laki dengan gaya Surabaya.",
            exampleSentence: "Cak Rudi, piye kabare?",
            exampleTranslation: "Cak Rudi, apa kabar?",
            requires: [],
            reviewStatus: .reviewed,
            cafeReplayScene: nil,
            practiceCard: GuidedPracticeCard(
                contextId: "ngobrol_u2_cak",
                partnerPersonaId: "char_hendra_k",
                settingLabel: "Kenalan dengan Cak Rudi",
                partnerLine: "Halo rek! Nang Suroboyo, nyeluk aku opo?",
                partnerTranslation: "Halo teman! Di Surabaya, memanggil aku apa?",
                goalIndonesian: "Sapa Rudi dengan panggilan khas Surabaya untuk kakak laki-laki.",
                hint: "Panggilan khas Surabaya: “Cak”.",
                exampleReply: "Cak Rudi.",
                acceptedReplies: ["Cak", "Cak.", "Cak Rudi", "Cak Rudi."],
                fallbackExplanation: "“Cak” adalah panggilan akrab khas Surabaya untuk kakak laki-laki.",
                comprehensionContextId: "retry_comp_cak",
                comprehensionLine: "Bima menyapa tetangganya: “Cak, wis mangan?”",
                comprehensionQuestion: "Siapa yang disapa dengan sebutan “Cak”?",
                comprehensionOptions: [
                    GuidedPracticeOption(text: "Kakak laki-laki (gaya Surabaya)", correct: true),
                    GuidedPracticeOption(text: "Kakak perempuan", correct: false),
                    GuidedPracticeOption(text: "Ibu", correct: false),
                ],
                accessibleReplyChoices: ["Cak.", "Ning.", "Ibu."]
            )
        ),
        VocabularySense(
            id: "ar.noun.ning",
            revision: 1,
            form: "ning",
            dictionaryWord: "ning",
            variants: ["ning", "ning wulan"],
            glossIndonesian: "kakak perempuan (khas Surabaya)",
            register: .ngoko,
            registerNote: "Sapaan khas Surabaya & Sidoarjo untuk kakak perempuan, pasangan dari “Cak”.",
            partOfSpeech: ["kata sapaan"],
            contextNote: "Menyapa kakak perempuan dengan gaya khas Surabaya.",
            exampleSentence: "Ning Wulan, piye kabare?",
            exampleTranslation: "Kak Wulan, apa kabar?",
            requires: [],
            reviewStatus: .needsNativeReview(reason: "Kata “ning” 0 hit di korpus v3; verifikasi konteks pemakaian “Ning” vs “Mbak” di Surabaya–Sidoarjo."),
            cafeReplayScene: nil,
            practiceCard: GuidedPracticeCard(
                contextId: "ngobrol_u2_ning",
                partnerPersonaId: "char_bima",
                settingLabel: "Belajar sapaan Suroboyoan",
                partnerLine: "Pasangane “Cak” kanggo kakak wedok nang Suroboyo opo?",
                partnerTranslation: "Pasangannya “Cak” untuk kakak perempuan di Surabaya apa?",
                goalIndonesian: "Sebutkan sapaan khas Surabaya untuk kakak perempuan.",
                hint: "Mulai dengan huruf N: “Ning”.",
                exampleReply: "Ning.",
                acceptedReplies: ["Ning", "Ning.", "Ning Wulan"],
                fallbackExplanation: "“Ning” adalah panggilan khas Surabaya untuk kakak perempuan.",
                comprehensionContextId: "retry_comp_ning",
                comprehensionLine: "Cak Rudi menyapa tamu: “Ning, gelem banyu?”",
                comprehensionQuestion: "Siapa yang disapa Cak Rudi?",
                comprehensionOptions: [
                    GuidedPracticeOption(text: "Kakak perempuan (gaya Surabaya)", correct: true),
                    GuidedPracticeOption(text: "Kakak laki-laki", correct: false),
                    GuidedPracticeOption(text: "Ayah", correct: false),
                ],
                accessibleReplyChoices: ["Ning.", "Cak.", "Bapak."]
            )
        ),
        VocabularySense(
            id: "ar.noun.bapak",
            revision: 1,
            form: "bapak",
            dictionaryWord: "bapak",
            variants: ["bapak", "bapakku"],
            glossIndonesian: "bapak, ayah",
            register: .ngoko,
            registerNote: nil,
            partOfSpeech: ["kata benda"],
            contextNote: "Menyebutkan ayah dalam keluarga.",
            exampleSentence: "Bapak nang omah.",
            exampleTranslation: "Ayah di rumah.",
            requires: [],
            reviewStatus: .reviewed,
            cafeReplayScene: nil,
            practiceCard: GuidedPracticeCard(
                contextId: "ngobrol_u2_bapak",
                partnerPersonaId: "char_bima",
                settingLabel: "Mengenal keluarga Bima",
                partnerLine: "Sapa sing lagi ngombe kopi nang teras?",
                partnerTranslation: "Siapa yang sedang minum kopi di teras?",
                goalIndonesian: "Jawab “Bapak” dalam bahasa Jawa.",
                hint: "Sama seperti bahasa Indonesia: “Bapak”.",
                exampleReply: "Bapak.",
                acceptedReplies: ["Bapak", "Bapak.", "Bapakku"],
                fallbackExplanation: "“Bapak” berarti “ayah / bapak”.",
                comprehensionContextId: "retry_comp_bapak",
                comprehensionLine: "Bima bercerita: “Bapak wis mangan nang omah.”",
                comprehensionQuestion: "Siapa yang sudah makan di rumah?",
                comprehensionOptions: [
                    GuidedPracticeOption(text: "Ayah / Bapak", correct: true),
                    GuidedPracticeOption(text: "Ibu", correct: false),
                    GuidedPracticeOption(text: "Adik", correct: false),
                ],
                accessibleReplyChoices: ["Bapak.", "Ibu.", "Adhi."]
            )
        ),
        VocabularySense(
            id: "ar.noun.ibu",
            revision: 1,
            form: "ibu",
            dictionaryWord: "ibu",
            variants: ["ibu", "ibuku"],
            glossIndonesian: "ibu",
            register: .ngoko,
            registerNote: nil,
            partOfSpeech: ["kata benda"],
            contextNote: "Menyebutkan ibu dalam keluarga.",
            exampleSentence: "Ibu lagi nang omah.",
            exampleTranslation: "Ibu sedang di rumah.",
            requires: [],
            reviewStatus: .reviewed,
            cafeReplayScene: nil,
            practiceCard: GuidedPracticeCard(
                contextId: "ngobrol_u2_ibu",
                partnerPersonaId: "char_bima",
                settingLabel: "Di rumah keluarga Bima",
                partnerLine: "Sapa sing masak nang omah?",
                partnerTranslation: "Siapa yang memasak di rumah?",
                goalIndonesian: "Jawab “Ibu” dalam bahasa Jawa.",
                hint: "Sebutkan “Ibu”.",
                exampleReply: "Ibu.",
                acceptedReplies: ["Ibu", "Ibu.", "Ibuku"],
                fallbackExplanation: "“Ibu” berarti “ibu”.",
                comprehensionContextId: "retry_comp_ibu",
                comprehensionLine: "Bima berkata: “Ibu wis ngombe banyu.”",
                comprehensionQuestion: "Siapa yang sudah minum air?",
                comprehensionOptions: [
                    GuidedPracticeOption(text: "Ibu", correct: true),
                    GuidedPracticeOption(text: "Bapak", correct: false),
                    GuidedPracticeOption(text: "Teman", correct: false),
                ],
                accessibleReplyChoices: ["Ibu.", "Bapak.", "Kanca."]
            )
        ),
        VocabularySense(
            id: "ar.adj.cedhak",
            revision: 1,
            form: "cedhak",
            dictionaryWord: "cedhak",
            variants: ["cedhak", "cedek", "cedhak omah", "cedek omah"],
            glossIndonesian: "dekat",
            register: .ngoko,
            registerNote: "Bentuk lisan Surabaya sering diucapkan dan ditulis “cedek”.",
            partOfSpeech: ["kata sifat"],
            contextNote: "Menjelaskan jarak rumah atau warung yang dekat.",
            exampleSentence: "Omahku cedhak warung.",
            exampleTranslation: "Rumahku dekat warung.",
            requires: ["ar.noun.omah"],
            reviewStatus: .needsNativeReview(reason: "Di korpus v3 ejaan lisan “cedek” (200 hit) sangat dominan dibanding “cedhak” (8 hit); tinjau ejaan tampilan utama."),
            cafeReplayScene: nil,
            practiceCard: GuidedPracticeCard(
                contextId: "ngobrol_u2_cedhak",
                partnerPersonaId: "char_hendra_k",
                settingLabel: "Arah ke warung Cak Rudi",
                partnerLine: "Omahmu cedhak warungku ta?",
                partnerTranslation: "Rumahmu dekat warungku ya?",
                goalIndonesian: "Jawab dalam bahasa Jawa bahwa lokasinya “dekat”.",
                hint: "Kata untuk “dekat” adalah “cedhak” (atau “cedek”).",
                exampleReply: "Cedhak.",
                acceptedReplies: ["Cedhak", "Cedhak.", "Cedek", "Cedek.", "Omahku cedhak", "Omahku cedek"],
                fallbackExplanation: "“Cedhak” (lisan: “cedek”) berarti “dekat”.",
                comprehensionContextId: "retry_comp_cedhak",
                comprehensionLine: "Cak Rudi menjelaskan: “Warungku cedhak omah Bima.”",
                comprehensionQuestion: "Di mana letak warung Cak Rudi?",
                comprehensionOptions: [
                    GuidedPracticeOption(text: "Dekat rumah Bima", correct: true),
                    GuidedPracticeOption(text: "Jauh dari rumah Bima", correct: false),
                    GuidedPracticeOption(text: "Di gunung", correct: false),
                ],
                accessibleReplyChoices: ["Cedhak.", "Omah.", "Kanca."]
            )
        ),
    ]

    // MARK: - Unit 3 Core Catalog (9 required items — Nang Warung Kopi, Cak Rudi -> Sinta)

    static let unit3Core: [VocabularySense] = [
        VocabularySense(
            id: "ar.noun.warung",
            revision: 1,
            form: "warung",
            dictionaryWord: "warung",
            variants: ["warung", "nang warung", "warkop"],
            glossIndonesian: "warung, kedai makan",
            register: .ngoko,
            registerNote: "Untuk kedai kopi santai, arek Suroboyo juga sering menyebut “warkop”.",
            partOfSpeech: ["kata benda"],
            contextNote: "Menyebut tempat makan atau ngopi santai.",
            exampleSentence: "Ayo ngopi nang warung.",
            exampleTranslation: "Ayo ngopi di warung.",
            requires: [],
            reviewStatus: .reviewed,
            cafeReplayScene: nil,
            practiceCard: GuidedPracticeCard(
                contextId: "ngobrol_u3_warung",
                partnerPersonaId: "char_hendra_k",
                settingLabel: "Di depan warung Cak Rudi",
                partnerLine: "Awakmu mampir nang ndi iki?",
                partnerTranslation: "Kamu mampir ke mana ini?",
                goalIndonesian: "Jawab bahwa kamu mampir ke “warung” dalam bahasa Jawa.",
                hint: "Kata untuk kedai makan/kopi: “warung”.",
                exampleReply: "Nang warung.",
                acceptedReplies: ["Warung", "Warung.", "Nang warung", "Warkop", "Nang warkop"],
                fallbackExplanation: "“Warung” adalah tempat makan atau minum santai.",
                comprehensionContextId: "retry_comp_warung",
                comprehensionLine: "Sinta berkata: “Aku lagi nang warung Cak Rudi.”",
                comprehensionQuestion: "Di mana Sinta sekarang?",
                comprehensionOptions: [
                    GuidedPracticeOption(text: "Di warung Cak Rudi", correct: true),
                    GuidedPracticeOption(text: "Di kereta", correct: false),
                    GuidedPracticeOption(text: "Di rumah", correct: false),
                ],
                accessibleReplyChoices: ["Nang warung.", "Nang omah.", "Kopi."]
            )
        ),
        VocabularySense(
            id: "ar.noun.kopi",
            revision: 1,
            form: "kopi",
            dictionaryWord: "kopi",
            variants: ["kopi", "kopi ireng", "pesen kopi", "pesen kopi siji"],
            glossIndonesian: "kopi",
            register: .ngoko,
            registerNote: nil,
            partOfSpeech: ["kata benda"],
            contextNote: "Memesan minuman kopi di warung.",
            exampleSentence: "Cak, pesen kopi siji.",
            exampleTranslation: "Cak, pesan kopi satu.",
            requires: ["ar.verb.pesen"],
            reviewStatus: .reviewed,
            cafeReplayScene: nil,
            practiceCard: GuidedPracticeCard(
                contextId: "ngobrol_u3_kopi",
                partnerPersonaId: "char_hendra_k",
                settingLabel: "Memesan di Warung Cak Rudi",
                partnerLine: "Arep pesen minuman opo, Rek?",
                partnerTranslation: "Mau pesan minuman apa, teman?",
                goalIndonesian: "Pesan “kopi” kepada Cak Rudi dalam bahasa Jawa.",
                hint: "Gunakan kata “kopi” (bisa dengan “pesen kopi siji”).",
                exampleReply: "Pesen kopi siji.",
                acceptedReplies: ["Kopi", "Kopi.", "Pesen kopi", "Pesen kopi siji", "Kopi ireng", "Pesen kopi ireng siji"],
                fallbackExplanation: "“Kopi” berarti “kopi”.",
                comprehensionContextId: "retry_comp_kopi",
                comprehensionLine: "Bima berkata: “Cak, aku pesen kopi siji.”",
                comprehensionQuestion: "Apa yang dipesan Bima?",
                comprehensionOptions: [
                    GuidedPracticeOption(text: "Satu kopi", correct: true),
                    GuidedPracticeOption(text: "Satu air putih", correct: false),
                    GuidedPracticeOption(text: "Makanan pedas", correct: false),
                ],
                accessibleReplyChoices: ["Pesen kopi siji.", "Banyu siji.", "Gak usah legi."]
            )
        ),
        VocabularySense(
            id: "ar.adj.ireng",
            revision: 1,
            form: "ireng",
            dictionaryWord: "ireng",
            variants: ["ireng", "kopi ireng", "pesen kopi ireng"],
            glossIndonesian: "hitam",
            register: .ngoko,
            registerNote: nil,
            partOfSpeech: ["kata sifat"],
            contextNote: "Memesan kopi hitam atau menyebut warna hitam.",
            exampleSentence: "Pesen kopi ireng siji.",
            exampleTranslation: "Pesan kopi hitam satu.",
            requires: ["ar.noun.kopi"],
            reviewStatus: .reviewed,
            cafeReplayScene: nil,
            practiceCard: GuidedPracticeCard(
                contextId: "ngobrol_u3_ireng",
                partnerPersonaId: "char_hendra_k",
                settingLabel: "Memilih jenis kopi",
                partnerLine: "Kopine sing ireng opo sing susu?",
                partnerTranslation: "Kopinya yang hitam atau yang susu?",
                goalIndonesian: "Jawab dalam bahasa Jawa bahwa kamu mau yang “hitam”.",
                hint: "Kata warna “hitam” dalam bahasa Jawa.",
                exampleReply: "Kopi ireng.",
                acceptedReplies: ["Ireng", "Ireng.", "Kopi ireng", "Kopi ireng.", "Pesen kopi ireng"],
                fallbackExplanation: "“Ireng” berarti “hitam”. “Kopi ireng” berarti “kopi hitam”.",
                comprehensionContextId: "retry_comp_ireng",
                comprehensionLine: "Sinta berkata: “Cak, kopi ireng siji.”",
                comprehensionQuestion: "Jenis kopi apa yang dipesan Sinta?",
                comprehensionOptions: [
                    GuidedPracticeOption(text: "Kopi hitam", correct: true),
                    GuidedPracticeOption(text: "Kopi manis", correct: false),
                    GuidedPracticeOption(text: "Air dingin", correct: false),
                ],
                accessibleReplyChoices: ["Kopi ireng.", "Legi.", "Pait."]
            )
        ),
        VocabularySense(
            id: "ar.adj.legi",
            revision: 1,
            form: "legi",
            dictionaryWord: "legi",
            variants: ["legi", "kopi legi"],
            glossIndonesian: "manis",
            register: .ngoko,
            registerNote: nil,
            partOfSpeech: ["kata sifat"],
            contextNote: "Menjelaskan rasa manis pada makanan atau minuman.",
            exampleSentence: "Teh iki rasane legi.",
            exampleTranslation: "Teh ini rasanya manis.",
            requires: [],
            reviewStatus: .needsNativeReview(reason: "Pada uji diagnostik v3, model melewatkan arti “legi” 3/3 kali; pertahankan evaluasi deterministik lokal."),
            cafeReplayScene: nil,
            practiceCard: GuidedPracticeCard(
                contextId: "ngobrol_u3_legi",
                partnerPersonaId: "char_hendra_k",
                settingLabel: "Mencicipi minuman di warung",
                partnerLine: "Minuman iki rasane manis opo pait?",
                partnerTranslation: "Minuman ini rasanya manis atau pahit?",
                goalIndonesian: "Jawab “Manis” dalam bahasa Jawa.",
                hint: "Satu kata untuk “manis”.",
                exampleReply: "Legi.",
                acceptedReplies: ["Legi", "Legi.", "Rasane legi"],
                fallbackExplanation: "“Legi” berarti “manis”.",
                comprehensionContextId: "retry_comp_legi",
                comprehensionLine: "Sinta mencicipi minuman lalu berkata: “Wah, legi!”",
                comprehensionQuestion: "Bagaimana rasa minuman Sinta?",
                comprehensionOptions: [
                    GuidedPracticeOption(text: "Manis", correct: true),
                    GuidedPracticeOption(text: "Pahit", correct: false),
                    GuidedPracticeOption(text: "Pedas", correct: false),
                ],
                accessibleReplyChoices: ["Legi.", "Pait.", "Asin."]
            )
        ),
        VocabularySense(
            id: "ar.adj.pedhes",
            revision: 1,
            form: "pedhes",
            dictionaryWord: "pedhes",
            variants: ["pedhes", "pedes", "pedhes pol", "pedes pol"],
            glossIndonesian: "pedas",
            register: .ngoko,
            registerNote: "Ejaan baku memakai “dh” (pedhes); tulisan santai Surabaya umumnya “pedes”.",
            partOfSpeech: ["kata sifat"],
            contextNote: "Menggambarkan rasa sambal atau makanan pedas.",
            exampleSentence: "Sambel Cak Rudi pedhes pol!",
            exampleTranslation: "Sambal Cak Rudi pedas sekali!",
            requires: [],
            reviewStatus: .needsNativeReview(reason: "Di korpus v3 bentuk “pedes” muncul 66 kali sedangkan “pedhes” 0 kali; keduanya diterima, namun tinjau bentuk tampilan utama."),
            cafeReplayScene: nil,
            practiceCard: GuidedPracticeCard(
                contextId: "ngobrol_u3_pedhes",
                partnerPersonaId: "char_hendra_k",
                settingLabel: "Sambal terasi Cak Rudi",
                partnerLine: "Piye sambel terasiku?",
                partnerTranslation: "Bagaimana sambal terasiku?",
                goalIndonesian: "Jawab dalam bahasa Jawa bahwa sambalnya “pedas”.",
                hint: "Kata untuk “pedas” (“pedhes” atau “pedes”).",
                exampleReply: "Pedhes.",
                acceptedReplies: ["Pedhes", "Pedhes.", "Pedes", "Pedes.", "Pedhes pol", "Pedes pol"],
                fallbackExplanation: "“Pedhes” (atau “pedes”) berarti “pedas”.",
                comprehensionContextId: "retry_comp_pedhes",
                comprehensionLine: "Sinta berkata: “Sambel iki pedhes pol!”",
                comprehensionQuestion: "Bagaimana rasa sambal itu?",
                comprehensionOptions: [
                    GuidedPracticeOption(text: "Pedas", correct: true),
                    GuidedPracticeOption(text: "Manis", correct: false),
                    GuidedPracticeOption(text: "Asin", correct: false),
                ],
                accessibleReplyChoices: ["Pedhes.", "Legi.", "Asin."]
            )
        ),
        VocabularySense(
            id: "ar.adj.pait",
            revision: 1,
            form: "pait",
            dictionaryWord: "pait",
            variants: ["pait", "kopi pait", "rasane pait"],
            glossIndonesian: "pahit",
            register: .ngoko,
            registerNote: nil,
            partOfSpeech: ["kata sifat"],
            contextNote: "Menggambarkan rasa kopi hitam tanpa gula.",
            exampleSentence: "Kopi ireng iki pait.",
            exampleTranslation: "Kopi hitam ini pahit.",
            requires: [],
            reviewStatus: .reviewed,
            cafeReplayScene: nil,
            practiceCard: GuidedPracticeCard(
                contextId: "ngobrol_u3_pait",
                partnerPersonaId: "char_sinta",
                settingLabel: "Mencicipi kopi hitam bersama Sinta",
                partnerLine: "Kopi ireng gak usah legi iku rasane piye?",
                partnerTranslation: "Kopi hitam tanpa manis itu rasanya bagaimana?",
                goalIndonesian: "Jawab “Pahit” dalam bahasa Jawa.",
                hint: "Kata untuk “pahit” tanpa huruf h: “pait”.",
                exampleReply: "Pait.",
                acceptedReplies: ["Pait", "Pait.", "Rasane pait", "Kopi pait"],
                fallbackExplanation: "“Pait” berarti “pahit”.",
                comprehensionContextId: "retry_comp_pait",
                comprehensionLine: "Cak Rudi berkata: “Kopi iki pait, gak usah legi.”",
                comprehensionQuestion: "Apa rasa kopi itu?",
                comprehensionOptions: [
                    GuidedPracticeOption(text: "Pahit", correct: true),
                    GuidedPracticeOption(text: "Asin", correct: false),
                    GuidedPracticeOption(text: "Manis", correct: false),
                ],
                accessibleReplyChoices: ["Pait.", "Legi.", "Enak."]
            )
        ),
        VocabularySense(
            id: "ar.adj.asin",
            revision: 1,
            form: "asin",
            dictionaryWord: "asin",
            variants: ["asin", "rasane asin"],
            glossIndonesian: "asin",
            register: .ngoko,
            registerNote: nil,
            partOfSpeech: ["kata sifat"],
            contextNote: "Menggambarkan rasa makanan yang asin.",
            exampleSentence: "Lawuh iki rasane asin.",
            exampleTranslation: "Lauk ini rasanya asin.",
            requires: [],
            reviewStatus: .reviewed,
            cafeReplayScene: nil,
            practiceCard: GuidedPracticeCard(
                contextId: "ngobrol_u3_asin",
                partnerPersonaId: "char_sinta",
                settingLabel: "Mencicipi lauk bersama Sinta",
                partnerLine: "Iwak goreng iki rasane legi opo asin?",
                partnerTranslation: "Ikan goreng ini rasanya manis atau asin?",
                goalIndonesian: "Jawab “Asin” dalam bahasa Jawa.",
                hint: "Sama seperti bahasa Indonesia: “asin”.",
                exampleReply: "Asin.",
                acceptedReplies: ["Asin", "Asin.", "Rasane asin"],
                fallbackExplanation: "“Asin” berarti “asin”.",
                comprehensionContextId: "retry_comp_asin",
                comprehensionLine: "Bima mencicipi kuah: “Wah, iki rasane asin.”",
                comprehensionQuestion: "Bagaimana rasa kuah itu?",
                comprehensionOptions: [
                    GuidedPracticeOption(text: "Asin", correct: true),
                    GuidedPracticeOption(text: "Pahit", correct: false),
                    GuidedPracticeOption(text: "Manis", correct: false),
                ],
                accessibleReplyChoices: ["Asin.", "Pait.", "Pedhes."]
            )
        ),
        VocabularySense(
            id: "ar.adj.enak",
            revision: 1,
            form: "enak",
            dictionaryWord: "enak",
            variants: ["enak", "enak pol", "enak banget"],
            glossIndonesian: "enak, lezat",
            register: .ngoko,
            registerNote: nil,
            partOfSpeech: ["kata sifat"],
            contextNote: "Memuji makanan atau minuman di warung.",
            exampleSentence: "Kopi nang warung iki enak!",
            exampleTranslation: "Kopi di warung ini enak!",
            requires: [],
            reviewStatus: .reviewed,
            cafeReplayScene: nil,
            practiceCard: GuidedPracticeCard(
                contextId: "ngobrol_u3_enak",
                partnerPersonaId: "char_hendra_k",
                settingLabel: "Selesai makan di Warung Cak Rudi",
                partnerLine: "Piye masakan warungku, Rek?",
                partnerTranslation: "Bagaimana masakan warungku, teman?",
                goalIndonesian: "Puji masakan Cak Rudi dengan kata “Enak”.",
                hint: "Katakan “Enak” (atau “Enak pol”).",
                exampleReply: "Enak!",
                acceptedReplies: ["Enak", "Enak.", "Enak!", "Enak pol", "Enak banget"],
                fallbackExplanation: "“Enak” berarti “enak / lezat”.",
                comprehensionContextId: "retry_comp_enak",
                comprehensionLine: "Sinta tersenyum sambil berkata: “Wah, enak pol!”",
                comprehensionQuestion: "Apa pendapat Sinta tentang makanannya?",
                comprehensionOptions: [
                    GuidedPracticeOption(text: "Sangat enak", correct: true),
                    GuidedPracticeOption(text: "Terlalu pahit", correct: false),
                    GuidedPracticeOption(text: "Belum matang", correct: false),
                ],
                accessibleReplyChoices: ["Enak!", "Pait.", "Kesel."]
            )
        ),
        VocabularySense(
            id: "ar.expr.matur_nuwun",
            revision: 1,
            form: "matur nuwun",
            dictionaryWord: "matur nuwun",
            variants: ["matur nuwun", "matur nuwun cak", "suwun", "suwun cak", "suwun rek"],
            glossIndonesian: "terima kasih",
            register: .krama,
            registerNote: "Ungkapan sopan (Krama) yang umum dipakai ke penjual warung atau orang lebih tua; ke teman akrab sering disingkat “suwun”.",
            partOfSpeech: ["ungkapan", "krama"],
            contextNote: "Berterima kasih setelah menerima pesanan atau bantuan.",
            exampleSentence: "Matur nuwun, Cak Rudi.",
            exampleTranslation: "Terima kasih, Cak Rudi.",
            requires: [],
            reviewStatus: .needsNativeReview(reason: "“matur nuwun” (Krama, 2 hit v3) diajarkan bersama catatan register vs “suwun” (Ngoko akrab, 21 hit v3); verifikasi penerimaan kedua bentuk."),
            cafeReplayScene: nil,
            practiceCard: GuidedPracticeCard(
                contextId: "ngobrol_u3_matur_nuwun",
                partnerPersonaId: "char_hendra_k",
                settingLabel: "Menerima kopi dari Cak Rudi",
                partnerLine: "Iki kopi irengmu, Rek. Monggo.",
                partnerTranslation: "Ini kopi hitammu, teman. Silakan.",
                goalIndonesian: "Ucapkan “Terima kasih” dengan sopan kepada Cak Rudi.",
                hint: "Gunakan ungkapan sopan dua kata: “Matur nuwun”.",
                exampleReply: "Matur nuwun, Cak.",
                acceptedReplies: ["Matur nuwun", "Matur nuwun.", "Matur nuwun cak", "Matur nuwun, Cak.", "Matur nuwun Cak Rudi", "Suwun", "Suwun cak"],
                fallbackExplanation: "“Matur nuwun” adalah ucapan terima kasih yang sopan; “suwun” dipakai ke teman akrab.",
                comprehensionContextId: "retry_comp_matur_nuwun",
                comprehensionLine: "Sinta menerima pesanan lalu berkata: “Matur nuwun, Cak!”",
                comprehensionQuestion: "Apa yang diucapkan Sinta?",
                comprehensionOptions: [
                    GuidedPracticeOption(text: "Terima kasih", correct: true),
                    GuidedPracticeOption(text: "Apa kabar", correct: false),
                    GuidedPracticeOption(text: "Sudah makan", correct: false),
                ],
                accessibleReplyChoices: ["Matur nuwun.", "Piye kabare?", "Pesen siji."]
            )
        ),
    ]

    // MARK: - Unit 4 Core Catalog (8 required items — Nang Gunung, Sinta -> Wulan)

    static let unit4Core: [VocabularySense] = [
        VocabularySense(
            id: "ar.adj.adem",
            revision: 1,
            form: "adem",
            dictionaryWord: "adem",
            variants: ["adem", "adem pol", "hawane adem"],
            glossIndonesian: "sejuk, dingin",
            register: .ngoko,
            registerNote: nil,
            partOfSpeech: ["kata sifat"],
            contextNote: "Menggambarkan udara sejuk di gunung atau minuman dingin.",
            exampleSentence: "Hawane nang gunung adem pol!",
            exampleTranslation: "Udara di gunung sejuk sekali!",
            requires: [],
            reviewStatus: .reviewed,
            cafeReplayScene: nil,
            practiceCard: GuidedPracticeCard(
                contextId: "ngobrol_u4_adem",
                partnerPersonaId: "char_sinta",
                settingLabel: "Tiba di kaki gunung bersama Sinta",
                partnerLine: "Piye hawane nang kene?",
                partnerTranslation: "Bagaimana udaranya di sini?",
                goalIndonesian: "Jawab dalam bahasa Jawa bahwa udaranya “sejuk / dingin”.",
                hint: "Satu kata untuk “sejuk / dingin”.",
                exampleReply: "Adem.",
                acceptedReplies: ["Adem", "Adem.", "Adem pol", "Hawane adem", "Hawane adem pol"],
                fallbackExplanation: "“Adem” berarti “sejuk” atau “dingin”.",
                comprehensionContextId: "retry_comp_adem",
                comprehensionLine: "Wulan mengenakan jaket dan berkata: “Wah, nang kene adem!”",
                comprehensionQuestion: "Bagaimana udara di tempat Wulan?",
                comprehensionOptions: [
                    GuidedPracticeOption(text: "Sejuk / dingin", correct: true),
                    GuidedPracticeOption(text: "Panas sekali", correct: false),
                    GuidedPracticeOption(text: "Sangat pedas", correct: false),
                ],
                accessibleReplyChoices: ["Adem.", "Enak.", "Kesel."]
            )
        ),
        VocabularySense(
            id: "ar.noun.sepur",
            revision: 1,
            form: "sepur",
            dictionaryWord: "sepur",
            variants: ["sepur", "numpak sepur", "saka sepur"],
            glossIndonesian: "kereta api",
            register: .ngoko,
            registerNote: nil,
            partOfSpeech: ["kata benda"],
            contextNote: "Menceritakan perjalanan naik kereta api.",
            exampleSentence: "Aku ndelok gunung saka sepur.",
            exampleTranslation: "Aku melihat gunung dari kereta api.",
            requires: [],
            reviewStatus: .reviewed,
            cafeReplayScene: nil,
            practiceCard: GuidedPracticeCard(
                contextId: "ngobrol_u4_sepur",
                partnerPersonaId: "char_sinta",
                settingLabel: "Di stasiun bersama Sinta",
                partnerLine: "Awakmu mangkat nang gunung numpak opo?",
                partnerTranslation: "Kamu berangkat ke gunung naik apa?",
                goalIndonesian: "Jawab “Kereta api” dalam bahasa Jawa.",
                hint: "Kata untuk “kereta api” dalam bahasa Jawa.",
                exampleReply: "Sepur.",
                acceptedReplies: ["Sepur", "Sepur.", "Numpak sepur", "Aku numpak sepur"],
                fallbackExplanation: "“Sepur” berarti “kereta api”.",
                comprehensionContextId: "retry_comp_sepur",
                comprehensionLine: "Wulan berkata: “Esuk iki aku numpak sepur.”",
                comprehensionQuestion: "Wulan berangkat naik apa?",
                comprehensionOptions: [
                    GuidedPracticeOption(text: "Kereta api", correct: true),
                    GuidedPracticeOption(text: "Perahu", correct: false),
                    GuidedPracticeOption(text: "Sepeda", correct: false),
                ],
                accessibleReplyChoices: ["Sepur.", "Gunung.", "Omah."]
            )
        ),
        VocabularySense(
            id: "ar.noun.gunung",
            revision: 1,
            form: "gunung",
            dictionaryWord: "gunung",
            variants: ["gunung", "nang gunung", "ndelok gunung"],
            glossIndonesian: "gunung",
            register: .ngoko,
            registerNote: nil,
            partOfSpeech: ["kata benda"],
            contextNote: "Menyebutkan gunung atau tujuan wisata dataran tinggi.",
            exampleSentence: "Nang gunung hawane adem.",
            exampleTranslation: "Di gunung udaranya sejuk.",
            requires: [],
            reviewStatus: .reviewed,
            cafeReplayScene: nil,
            practiceCard: GuidedPracticeCard(
                contextId: "ngobrol_u4_gunung",
                partnerPersonaId: "char_sinta",
                settingLabel: "Melihat jendela kereta bersama Sinta",
                partnerLine: "Saka jendela sepur, awakmu ndelok opo?",
                partnerTranslation: "Dari jendela kereta, kamu melihat apa?",
                goalIndonesian: "Jawab “Gunung” dalam bahasa Jawa.",
                hint: "Sama dengan bahasa Indonesia: “Gunung”.",
                exampleReply: "Gunung.",
                acceptedReplies: ["Gunung", "Gunung.", "Ndelok gunung", "Aku ndelok gunung"],
                fallbackExplanation: "“Gunung” berarti “gunung”.",
                comprehensionContextId: "retry_comp_gunung",
                comprehensionLine: "Sinta menunjuk keluar jendela: “Aku ndelok gunung!”",
                comprehensionQuestion: "Apa yang dilihat Sinta?",
                comprehensionOptions: [
                    GuidedPracticeOption(text: "Gunung", correct: true),
                    GuidedPracticeOption(text: "Warung", correct: false),
                    GuidedPracticeOption(text: "Kereta", correct: false),
                ],
                accessibleReplyChoices: ["Gunung.", "Sepur.", "Warung."]
            )
        ),
        VocabularySense(
            id: "ar.verb.ndelok",
            revision: 1,
            form: "ndelok",
            dictionaryWord: "ndelok",
            variants: ["ndelok", "ndelok gunung", "aku ndelok"],
            glossIndonesian: "melihat, menonton",
            register: .ngoko,
            registerNote: nil,
            partOfSpeech: ["kata kerja"],
            contextNote: "Mengatakan melihat pemandangan atau menonton sesuatu.",
            exampleSentence: "Aku ndelok gunung saka sepur.",
            exampleTranslation: "Aku melihat gunung dari kereta.",
            requires: ["ar.noun.gunung"],
            reviewStatus: .reviewed,
            cafeReplayScene: nil,
            practiceCard: GuidedPracticeCard(
                contextId: "ngobrol_u4_ndelok",
                partnerPersonaId: "char_sinta",
                settingLabel: "Di gardu pandang bersama Sinta",
                partnerLine: "Awakmu lagi ngopo nang pinggir jendela?",
                partnerTranslation: "Kamu sedang apa di pinggir jendela?",
                goalIndonesian: "Katakan kamu sedang “melihat gunung” dalam bahasa Jawa.",
                hint: "Kata kerja untuk “melihat” adalah “ndelok”.",
                exampleReply: "Ndelok gunung.",
                acceptedReplies: ["Ndelok", "Ndelok.", "Ndelok gunung", "Aku ndelok gunung", "Aku ndelok"],
                fallbackExplanation: "“Ndelok” berarti “melihat / menonton”.",
                comprehensionContextId: "retry_comp_ndelok",
                comprehensionLine: "Wulan berkata: “Ayo ndelok gunung bareng.”",
                comprehensionQuestion: "Apa yang diajak Wulan?",
                comprehensionOptions: [
                    GuidedPracticeOption(text: "Melihat gunung bersama", correct: true),
                    GuidedPracticeOption(text: "Pulang ke rumah", correct: false),
                    GuidedPracticeOption(text: "Memesan kopi", correct: false),
                ],
                accessibleReplyChoices: ["Ndelok gunung.", "Mulih.", "Pesen kopi."]
            )
        ),
        VocabularySense(
            id: "ar.noun.esuk",
            revision: 1,
            form: "esuk",
            dictionaryWord: "esuk",
            variants: ["esuk", "isuk", "esuk iki", "isuk iki"],
            glossIndonesian: "pagi",
            register: .ngoko,
            registerNote: "Bentuk lisan Surabaya sangat sering diucapkan “isuk”.",
            partOfSpeech: ["kata benda"],
            contextNote: "Menyebut waktu pagi hari.",
            exampleSentence: "Esuk iki hawane adem.",
            exampleTranslation: "Pagi ini udaranya sejuk.",
            requires: [],
            reviewStatus: .needsNativeReview(reason: "Di korpus v3 bentuk lisan “isuk” (190 hit) jauh lebih sering daripada “esuk” (11 hit); keduanya diterima."),
            cafeReplayScene: nil,
            practiceCard: GuidedPracticeCard(
                contextId: "ngobrol_u4_esuk",
                partnerPersonaId: "char_sinta",
                settingLabel: "Jadwal berangkat kereta",
                partnerLine: "Sepure mangkat pagi opo malam?",
                partnerTranslation: "Keretanya berangkat pagi atau malam?",
                goalIndonesian: "Jawab “Pagi” dalam bahasa Jawa.",
                hint: "Kata untuk “pagi” (“esuk” atau “isuk”).",
                exampleReply: "Esuk.",
                acceptedReplies: ["Esuk", "Esuk.", "Isuk", "Isuk.", "Esuk iki", "Isuk iki"],
                fallbackExplanation: "“Esuk” (lisan: “isuk”) berarti “pagi”.",
                comprehensionContextId: "retry_comp_esuk",
                comprehensionLine: "Wulan berkata: “Aku ngombe kopi pas esuk.”",
                comprehensionQuestion: "Kapan Wulan minum kopi?",
                comprehensionOptions: [
                    GuidedPracticeOption(text: "Pagi", correct: true),
                    GuidedPracticeOption(text: "Siang", correct: false),
                    GuidedPracticeOption(text: "Malam", correct: false),
                ],
                accessibleReplyChoices: ["Esuk.", "Awan.", "Bengi."]
            )
        ),
        VocabularySense(
            id: "ar.noun.awan",
            revision: 1,
            form: "awan",
            dictionaryWord: "awan",
            variants: ["awan", "awan iki"],
            glossIndonesian: "siang",
            register: .ngoko,
            registerNote: "Hati-hati false friend: dalam bahasa Jawa “awan” berarti “siang”, bukan awan di langit!",
            partOfSpeech: ["kata benda"],
            contextNote: "Menyebut waktu siang hari.",
            exampleSentence: "Awan iki ayo mangan nang warung.",
            exampleTranslation: "Siang ini ayo makan di warung.",
            requires: [],
            reviewStatus: .reviewed,
            cafeReplayScene: nil,
            practiceCard: GuidedPracticeCard(
                contextId: "ngobrol_u4_awan",
                partnerPersonaId: "char_wulan",
                settingLabel: "Rencana makan siang bersama Wulan",
                partnerLine: "Awakmu mangan jam loro siang ta?",
                partnerTranslation: "Kamu makan jam dua siang ya?",
                goalIndonesian: "Sebutkan kata untuk “siang” dalam bahasa Jawa.",
                hint: "Kata “siang” dalam bahasa Jawa adalah “awan”.",
                exampleReply: "Awan.",
                acceptedReplies: ["Awan", "Awan.", "Awan iki"],
                fallbackExplanation: "“Awan” dalam bahasa Jawa berarti “siang” (bukan awan di langit).",
                comprehensionContextId: "retry_comp_awan",
                comprehensionLine: "Sinta berkata: “Awan iki kita tekan gunung.”",
                comprehensionQuestion: "Kapan mereka tiba di gunung?",
                comprehensionOptions: [
                    GuidedPracticeOption(text: "Siang ini", correct: true),
                    GuidedPracticeOption(text: "Pagi ini", correct: false),
                    GuidedPracticeOption(text: "Malam ini", correct: false),
                ],
                accessibleReplyChoices: ["Awan.", "Esuk.", "Bengi."]
            )
        ),
        VocabularySense(
            id: "ar.noun.bengi",
            revision: 1,
            form: "bengi",
            dictionaryWord: "bengi",
            variants: ["bengi", "bengi iki"],
            glossIndonesian: "malam",
            register: .ngoko,
            registerNote: nil,
            partOfSpeech: ["kata benda"],
            contextNote: "Menyebut waktu malam hari.",
            exampleSentence: "Bengi iki hawane adem.",
            exampleTranslation: "Malam ini udaranya dingin.",
            requires: [],
            reviewStatus: .reviewed,
            cafeReplayScene: nil,
            practiceCard: GuidedPracticeCard(
                contextId: "ngobrol_u4_bengi",
                partnerPersonaId: "char_wulan",
                settingLabel: "Malam di penginapan gunung",
                partnerLine: "Kapan hawane paling adem, esuk opo malam?",
                partnerTranslation: "Kapan udaranya paling dingin, pagi atau malam?",
                goalIndonesian: "Jawab “Malam” dalam bahasa Jawa.",
                hint: "Kata untuk “malam” adalah “bengi”.",
                exampleReply: "Bengi.",
                acceptedReplies: ["Bengi", "Bengi.", "Bengi iki"],
                fallbackExplanation: "“Bengi” berarti “malam”.",
                comprehensionContextId: "retry_comp_bengi",
                comprehensionLine: "Sinta berkata: “Bengi iki adem pol!”",
                comprehensionQuestion: "Kapan udara terasa dingin sekali?",
                comprehensionOptions: [
                    GuidedPracticeOption(text: "Malam ini", correct: true),
                    GuidedPracticeOption(text: "Pagi ini", correct: false),
                    GuidedPracticeOption(text: "Siang ini", correct: false),
                ],
                accessibleReplyChoices: ["Bengi.", "Esuk.", "Awan."]
            )
        ),
        VocabularySense(
            id: "ar.verb.mulih",
            revision: 1,
            form: "mulih",
            dictionaryWord: "mulih",
            variants: ["mulih", "moleh", "aku mulih", "arep mulih", "aku arep mulih"],
            glossIndonesian: "pulang",
            register: .ngoko,
            registerNote: nil,
            partOfSpeech: ["kata kerja"],
            contextNote: "Pamit pulang setelah perjalanan atau berkumpul.",
            exampleSentence: "Aku arep mulih bengi iki.",
            exampleTranslation: "Aku mau pulang malam ini.",
            requires: [],
            reviewStatus: .reviewed,
            cafeReplayScene: nil,
            practiceCard: GuidedPracticeCard(
                contextId: "ngobrol_u4_mulih",
                partnerPersonaId: "char_wulan",
                settingLabel: "Selesai jalan-jalan bersama Wulan",
                partnerLine: "Wis bengi, awakmu arep ngopo?",
                partnerTranslation: "Sudah malam, kamu mau apa?",
                goalIndonesian: "Jawab dalam bahasa Jawa bahwa kamu mau “pulang”.",
                hint: "Kata kerja untuk “pulang” adalah “mulih”.",
                exampleReply: "Aku mulih.",
                acceptedReplies: ["Mulih", "Mulih.", "Moleh", "Aku mulih", "Arep mulih", "Aku arep mulih", "Aku arep mulih dhisik"],
                fallbackExplanation: "“Mulih” berarti “pulang”.",
                comprehensionContextId: "retry_comp_mulih",
                comprehensionLine: "Sinta berpamitan: “Aku mulih dhisik yo!”",
                comprehensionQuestion: "Apa yang akan dilakukan Sinta?",
                comprehensionOptions: [
                    GuidedPracticeOption(text: "Pulang dulu", correct: true),
                    GuidedPracticeOption(text: "Makan dulu", correct: false),
                    GuidedPracticeOption(text: "Memesan kopi", correct: false),
                ],
                accessibleReplyChoices: ["Mulih.", "Mangan.", "Ndelok."]
            )
        ),
    ]

    // MARK: - Unit 5 Core Catalog (6 required items — Dolan nang Pantai, Wulan -> Bima)

    static let unit5Core: [VocabularySense] = [
        VocabularySense(
            id: "ar.noun.segara",
            revision: 1,
            form: "segara",
            dictionaryWord: "segara",
            variants: ["segara", "segoro", "nang segara"],
            glossIndonesian: "laut",
            register: .ngoko,
            registerNote: "Dalam percakapan modern Arekan, “laut” atau “pantai” juga dipakai selain “segara/segoro”.",
            partOfSpeech: ["kata benda"],
            contextNote: "Menyebutkan laut saat bermain ke pantai.",
            exampleSentence: "Ayo dolan nang segara.",
            exampleTranslation: "Ayo jalan-jalan ke laut.",
            requires: [],
            reviewStatus: .needsNativeReview(reason: "Di korpus v3 “segara” 0 hit dan model v3 melabelinya “pantai”; verifikasi penggunaan “segara/segoro” untuk pemula."),
            cafeReplayScene: nil,
            practiceCard: GuidedPracticeCard(
                contextId: "ngobrol_u5_segara",
                partnerPersonaId: "char_wulan",
                settingLabel: "Rencana akhir pekan bersama Wulan",
                partnerLine: "Mari saka gunung, ayo dolan nang laut!",
                partnerTranslation: "Setelah dari gunung, ayo jalan-jalan ke laut!",
                goalIndonesian: "Sebutkan kata untuk “laut” dalam bahasa Jawa.",
                hint: "Kata untuk “laut” adalah “segara”.",
                exampleReply: "Segara.",
                acceptedReplies: ["Segara", "Segara.", "Segoro", "Nang segara", "Ayo nang segara"],
                fallbackExplanation: "“Segara” (lisan: “segoro”) berarti “laut”.",
                comprehensionContextId: "retry_comp_segara",
                comprehensionLine: "Bima berkata: “Ayo ndelok segara esuk iki!”",
                comprehensionQuestion: "Bima mengajak melihat apa?",
                comprehensionOptions: [
                    GuidedPracticeOption(text: "Laut", correct: true),
                    GuidedPracticeOption(text: "Gunung", correct: false),
                    GuidedPracticeOption(text: "Pasir", correct: false),
                ],
                accessibleReplyChoices: ["Segara.", "Wedhi.", "Prau."]
            )
        ),
        VocabularySense(
            id: "ar.noun.wedhi",
            revision: 1,
            form: "wedhi",
            dictionaryWord: "wedhi",
            variants: ["wedhi", "wedi"],
            glossIndonesian: "pasir",
            register: .ngoko,
            registerNote: "Perhatikan ejaan “dh”: “wedhi” berarti pasir, sedangkan “wedi” berarti takut.",
            partOfSpeech: ["kata benda"],
            contextNote: "Menyebutkan pasir di tepi pantai.",
            exampleSentence: "Wedhi nang pantai iki alus.",
            exampleTranslation: "Pasir di pantai ini halus.",
            requires: [],
            reviewStatus: .needsNativeReview(reason: "Perbedaan minimal “wedhi” (pasir) vs “wedi” (takut) perlu ditinjau agar pemula tidak tertukar."),
            cafeReplayScene: nil,
            practiceCard: GuidedPracticeCard(
                contextId: "ngobrol_u5_wedhi",
                partnerPersonaId: "char_wulan",
                settingLabel: "Berjalan di tepi pantai bersama Wulan",
                partnerLine: "Sing ana nang ngisor sikilmu nang pantai iku opo?",
                partnerTranslation: "Yang ada di bawah kakimu di pantai itu apa?",
                goalIndonesian: "Jawab “Pasir” dalam bahasa Jawa.",
                hint: "Kata untuk “pasir” memakai dh: “wedhi”.",
                exampleReply: "Wedhi.",
                acceptedReplies: ["Wedhi", "Wedhi."],
                fallbackExplanation: "“Wedhi” berarti “pasir” (berbeda dengan “wedi” yang berarti takut).",
                comprehensionContextId: "retry_comp_wedhi",
                comprehensionLine: "Bima berkata: “Adhi lagi dolan wedhi nang pantai.”",
                comprehensionQuestion: "Apa yang sedang dimainkan adik?",
                comprehensionOptions: [
                    GuidedPracticeOption(text: "Pasir", correct: true),
                    GuidedPracticeOption(text: "Ikan", correct: false),
                    GuidedPracticeOption(text: "Perahu", correct: false),
                ],
                accessibleReplyChoices: ["Wedhi.", "Iwak.", "Prau."]
            )
        ),
        VocabularySense(
            id: "ar.noun.prau",
            revision: 1,
            form: "prau",
            dictionaryWord: "prau",
            variants: ["prau", "perahu"],
            glossIndonesian: "perahu",
            register: .ngoko,
            registerNote: nil,
            partOfSpeech: ["kata benda"],
            contextNote: "Menyebut perahu nelayan di laut.",
            exampleSentence: "Aku ndelok prau nang segara.",
            exampleTranslation: "Aku melihat perahu di laut.",
            requires: [],
            reviewStatus: .reviewed,
            cafeReplayScene: nil,
            practiceCard: GuidedPracticeCard(
                contextId: "ngobrol_u5_prau",
                partnerPersonaId: "char_bima",
                settingLabel: "Melihat laut bersama Bima",
                partnerLine: "Nang tengah segara ana opo sing ngambang?",
                partnerTranslation: "Di tengah laut ada apa yang mengapung?",
                goalIndonesian: "Jawab “Perahu” dalam bahasa Jawa.",
                hint: "Kata untuk “perahu” tanpa huruf h: “prau”.",
                exampleReply: "Prau.",
                acceptedReplies: ["Prau", "Prau.", "Ndelok prau"],
                fallbackExplanation: "“Prau” berarti “perahu”.",
                comprehensionContextId: "retry_comp_prau",
                comprehensionLine: "Wulan menunjuk ke laut: “Ndelok prau iku!”",
                comprehensionQuestion: "Apa yang ditunjuk Wulan?",
                comprehensionOptions: [
                    GuidedPracticeOption(text: "Perahu", correct: true),
                    GuidedPracticeOption(text: "Kereta api", correct: false),
                    GuidedPracticeOption(text: "Pasir", correct: false),
                ],
                accessibleReplyChoices: ["Prau.", "Sepur.", "Wedhi."]
            )
        ),
        VocabularySense(
            id: "ar.noun.iwak",
            revision: 1,
            form: "iwak",
            dictionaryWord: "iwak",
            variants: ["iwak", "mangan iwak"],
            glossIndonesian: "ikan",
            register: .ngoko,
            registerNote: "Dalam bahasa Jawa sehari-hari, “iwak” juga sering berarti lauk hewani.",
            partOfSpeech: ["kata benda"],
            contextNote: "Menyebut ikan di laut atau hidangan ikan bakar di pantai.",
            exampleSentence: "Iwak bakar nang pantai enak pol.",
            exampleTranslation: "Ikan bakar di pantai enak sekali.",
            requires: [],
            reviewStatus: .reviewed,
            cafeReplayScene: nil,
            practiceCard: GuidedPracticeCard(
                contextId: "ngobrol_u5_iwak",
                partnerPersonaId: "char_bima",
                settingLabel: "Makan siang di pinggir pantai",
                partnerLine: "Awakmu arep pesen panganan opo nang pantai?",
                partnerTranslation: "Kamu mau pesan makanan apa di pantai?",
                goalIndonesian: "Jawab “Ikan” dalam bahasa Jawa.",
                hint: "Kata untuk “ikan” adalah “iwak”.",
                exampleReply: "Iwak.",
                acceptedReplies: ["Iwak", "Iwak.", "Pesen iwak", "Mangan iwak"],
                fallbackExplanation: "“Iwak” berarti “ikan”.",
                comprehensionContextId: "retry_comp_iwak",
                comprehensionLine: "Wulan berkata: “Iwak nang warung pantai iki enak.”",
                comprehensionQuestion: "Apa yang menurut Wulan enak?",
                comprehensionOptions: [
                    GuidedPracticeOption(text: "Ikan", correct: true),
                    GuidedPracticeOption(text: "Air", correct: false),
                    GuidedPracticeOption(text: "Kopi", correct: false),
                ],
                accessibleReplyChoices: ["Iwak.", "Banyu.", "Kopi."]
            )
        ),
        VocabularySense(
            id: "ar.verb.melu",
            revision: 1,
            form: "melu",
            dictionaryWord: "melu",
            variants: ["melu", "aku melu", "melu dolan"],
            glossIndonesian: "ikut",
            register: .ngoko,
            registerNote: nil,
            partOfSpeech: ["kata kerja"],
            contextNote: "Menanggapi ajakan teman untuk ikut pergi.",
            exampleSentence: "Aku melu dolan nang segara!",
            exampleTranslation: "Aku ikut jalan-jalan ke laut!",
            requires: [],
            reviewStatus: .reviewed,
            cafeReplayScene: nil,
            practiceCard: GuidedPracticeCard(
                contextId: "ngobrol_u5_melu",
                partnerPersonaId: "char_bima",
                settingLabel: "Ajakan Bima ke pantai",
                partnerLine: "Awakmu melu ndelok segara?",
                partnerTranslation: "Kamu ikut melihat laut?",
                goalIndonesian: "Jawab dalam bahasa Jawa bahwa kamu “ikut”.",
                hint: "Satu kata untuk “ikut”.",
                exampleReply: "Aku melu!",
                acceptedReplies: ["Melu", "Melu.", "Melu!", "Aku melu", "Aku melu!", "Aku melu dolan"],
                fallbackExplanation: "“Melu” berarti “ikut”.",
                comprehensionContextId: "retry_comp_melu",
                comprehensionLine: "Wulan bertanya: “Sinta melu dolan nang pantai ta?”",
                comprehensionQuestion: "Apa yang ditanyakan Wulan tentang Sinta?",
                comprehensionOptions: [
                    GuidedPracticeOption(text: "Apakah Sinta ikut jalan-jalan?", correct: true),
                    GuidedPracticeOption(text: "Apakah Sinta sudah pulang?", correct: false),
                    GuidedPracticeOption(text: "Apakah Sinta lapar?", correct: false),
                ],
                accessibleReplyChoices: ["Aku melu!", "Mulih.", "Durung."]
            )
        ),
        VocabularySense(
            id: "ar.verb.dolan",
            revision: 1,
            form: "dolan",
            dictionaryWord: "dolan",
            variants: ["dolan", "ayo dolan", "melu dolan", "dolan nang segara"],
            glossIndonesian: "main, jalan-jalan",
            register: .ngoko,
            registerNote: nil,
            partOfSpeech: ["kata kerja"],
            contextNote: "Mengajak atau membicarakan jalan-jalan santai bersama teman.",
            exampleSentence: "Ayo dolan bareng kanca.",
            exampleTranslation: "Ayo jalan-jalan bersama teman.",
            requires: [],
            reviewStatus: .reviewed,
            cafeReplayScene: nil,
            practiceCard: GuidedPracticeCard(
                contextId: "ngobrol_u5_dolan",
                partnerPersonaId: "char_wulan",
                settingLabel: "Merencanakan akhir pekan bersama Wulan",
                partnerLine: "Minggu iki awakmu arep ngopo bareng kanca?",
                partnerTranslation: "Minggu ini kamu mau apa bersama teman?",
                goalIndonesian: "Jawab “Jalan-jalan / main” dalam bahasa Jawa.",
                hint: "Kata untuk “main / jalan-jalan” adalah “dolan”.",
                exampleReply: "Dolan.",
                acceptedReplies: ["Dolan", "Dolan.", "Ayo dolan", "Dolan nang segara", "Aku dolan"],
                fallbackExplanation: "“Dolan” berarti “main” atau “jalan-jalan”.",
                comprehensionContextId: "retry_comp_dolan",
                comprehensionLine: "Bima mengajak: “Ayo dolan nang segara!”",
                comprehensionQuestion: "Apa yang diajak Bima?",
                comprehensionOptions: [
                    GuidedPracticeOption(text: "Jalan-jalan ke laut", correct: true),
                    GuidedPracticeOption(text: "Bekerja di rumah", correct: false),
                    GuidedPracticeOption(text: "Minum kopi di warung", correct: false),
                ],
                accessibleReplyChoices: ["Dolan.", "Mulih.", "Mangan."]
            )
        ),
    ]

    // MARK: - Supporting Senses (outside unit mastery denominator)

    static let supportingSenses: [VocabularySense] = [
        VocabularySense(
            id: "ar.word.piye",
            revision: 1,
            form: "piye",
            dictionaryWord: "piye",
            variants: ["piye"],
            glossIndonesian: "bagaimana",
            register: .ngoko,
            registerNote: nil,
            partOfSpeech: ["kata tanya"],
            contextNote: "Kata tanya untuk menanyakan keadaan atau cara.",
            exampleSentence: "Piye kabare, Rek?",
            exampleTranslation: "Bagaimana kabarnya, teman?",
            requires: [],
            reviewStatus: .reviewed,
            cafeReplayScene: nil,
            practiceCard: nil
        ),
        VocabularySense(
            id: "ar.noun.dulur",
            revision: 1,
            form: "dulur",
            dictionaryWord: "dulur",
            variants: ["dulur"],
            glossIndonesian: "saudara",
            register: .ngoko,
            registerNote: nil,
            partOfSpeech: ["kata benda"],
            contextNote: "Menyebut saudara atau kerabat dekat.",
            exampleSentence: "Dulurku akeh nang Sidoarjo.",
            exampleTranslation: "Saudaraku banyak di Sidoarjo.",
            requires: [],
            reviewStatus: .reviewed,
            cafeReplayScene: nil,
            practiceCard: nil
        ),
        VocabularySense(
            id: "ar.noun.mbak",
            revision: 1,
            form: "mbak",
            dictionaryWord: "mbak",
            variants: ["mbak"],
            glossIndonesian: "kakak perempuan",
            register: .ngoko,
            registerNote: nil,
            partOfSpeech: ["kata sapaan"],
            contextNote: "Sapaan umum untuk kakak perempuan.",
            exampleSentence: "Mbak Wulan lagi nang kafe.",
            exampleTranslation: "Mbak Wulan sedang di kafe.",
            requires: [],
            reviewStatus: .reviewed,
            cafeReplayScene: nil,
            practiceCard: nil
        ),
        VocabularySense(
            id: "ar.noun.sore",
            revision: 1,
            form: "sore",
            dictionaryWord: "sore",
            variants: ["sore"],
            glossIndonesian: "sore",
            register: .ngoko,
            registerNote: nil,
            partOfSpeech: ["kata benda"],
            contextNote: "Menyebut waktu sore hari.",
            exampleSentence: "Sore iki hawane adem.",
            exampleTranslation: "Sore ini udaranya sejuk.",
            requires: [],
            reviewStatus: .reviewed,
            cafeReplayScene: nil,
            practiceCard: nil
        ),
        VocabularySense(
            id: "ar.noun.hawa",
            revision: 1,
            form: "hawa",
            dictionaryWord: "hawa",
            variants: ["hawa", "hawane"],
            glossIndonesian: "udara, cuaca",
            register: .ngoko,
            registerNote: nil,
            partOfSpeech: ["kata benda"],
            contextNote: "Membicarakan cuaca atau udara sekitar.",
            exampleSentence: "Hawane nang gunung adem.",
            exampleTranslation: "Udara di gunung sejuk.",
            requires: [],
            reviewStatus: .reviewed,
            cafeReplayScene: nil,
            practiceCard: nil
        ),
        VocabularySense(
            id: "ar.noun.ombak",
            revision: 1,
            form: "ombak",
            dictionaryWord: "ombak",
            variants: ["ombak"],
            glossIndonesian: "ombak",
            register: .ngoko,
            registerNote: nil,
            partOfSpeech: ["kata benda"],
            contextNote: "Menyebut ombak di pantai.",
            exampleSentence: "Ayo ndelok ombak nang segara.",
            exampleTranslation: "Ayo melihat ombak di laut.",
            requires: [],
            reviewStatus: .reviewed,
            cafeReplayScene: nil,
            practiceCard: nil
        ),
        VocabularySense(
            id: "ar.interj.ayo",
            revision: 1,
            form: "ayo",
            dictionaryWord: "ayo",
            variants: ["ayo", "yuk"],
            glossIndonesian: "ayo, mari",
            register: .ngoko,
            registerNote: nil,
            partOfSpeech: ["ungkapan"],
            contextNote: "Mengajak teman melakukan sesuatu bersama.",
            exampleSentence: "Ayo dolan bareng kanca.",
            exampleTranslation: "Ayo jalan-jalan bersama teman.",
            requires: [],
            reviewStatus: .reviewed,
            cafeReplayScene: nil,
            practiceCard: nil
        ),
        VocabularySense(
            id: "ar.verb.arep",
            revision: 1,
            form: "arep",
            dictionaryWord: "arep",
            variants: ["arep"],
            glossIndonesian: "hendak, mau",
            register: .ngoko,
            registerNote: nil,
            partOfSpeech: ["kata kerja"],
            contextNote: "Menyatakan rencana atau niat.",
            exampleSentence: "Aku arep mulih dhisik.",
            exampleTranslation: "Aku mau pulang dulu.",
            requires: [],
            reviewStatus: .reviewed,
            cafeReplayScene: nil,
            practiceCard: nil
        ),
    ]
}
