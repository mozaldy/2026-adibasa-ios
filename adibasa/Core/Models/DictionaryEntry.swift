import Foundation

nonisolated struct DictionaryEntry: Codable, Identifiable, Hashable, Sendable {
    var id: String { word.lowercased() }
    let senseId: String?
    let word: String
    let definition: String
    let labels: [String]
    let exampleSentence: String

    enum CodingKeys: String, CodingKey {
        case senseId = "sense_id"
        case word
        case definition
        case labels
        case exampleSentence = "example_sentence"
    }

    init(
        word: String,
        definition: String,
        labels: [String],
        exampleSentence: String,
        senseId: String? = nil
    ) {
        self.senseId = senseId
        self.word = word
        self.definition = definition
        self.labels = labels
        self.exampleSentence = exampleSentence
    }

    var isKrama: Bool {
        labels.contains { label in
            let lower = label.lowercased()
            return lower.contains("krama")
        }
    }

    var registerBadge: String {
        if labels.contains(where: { $0.lowercased().contains("krama inggil") }) {
            return "Krama Inggil"
        }
        if isKrama {
            return "Krama"
        }
        return "Ngoko"
    }

    var partOfSpeechLabels: [String] {
        labels.filter { !$0.lowercased().contains("krama") }
    }
}

nonisolated enum DictionaryFilter: String, CaseIterable, Identifiable, Sendable {
    case all = "Semua"
    case ngoko = "Ngoko"
    case krama = "Krama"
    case kataKerja = "Kata Kerja"
    case kataBenda = "Kata Benda"
    case kataSifat = "Kata Sifat"
    case bookmarked = "Tersimpan"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .all: return "books.vertical"
        case .ngoko: return "bubble.left"
        case .krama: return "sparkles"
        case .kataKerja: return "figure.walk"
        case .kataBenda: return "cube"
        case .kataSifat: return "paintpalette"
        case .bookmarked: return "bookmark.fill"
        }
    }
}

/// Helpers for tokenizing chat text and resolving Javanese inflected words back to dictionary lemmas.
nonisolated enum JavaneseWordTokenizer {
    struct Token: Identifiable, Hashable, Sendable {
        let id: Int
        let raw: String
        let normalizedWord: String?
    }

    static func tokenize(_ text: String) -> [Token] {
        var tokens: [Token] = []
        var idx = 0
        let pattern = #"[\p{L}\p{M}'-]+|[^\p{L}\p{M}'-]+"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else {
            return [Token(id: 0, raw: text, normalizedWord: nil)]
        }
        let ns = text as NSString
        let matches = regex.matches(in: text, range: NSRange(location: 0, length: ns.length))
        for m in matches {
            let chunk = ns.substring(with: m.range)
            let cleaned = cleanWord(chunk)
            tokens.append(Token(id: idx, raw: chunk, normalizedWord: cleaned.isEmpty ? nil : cleaned))
            idx += 1
        }
        return tokens
    }

    static func cleanWord(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: CharacterSet.letters.inverted)
        return trimmed.lowercased()
    }

    /// Generates candidate root forms for Javanese inflections (possessives, suffixes, nasal prefixes).
    static func candidateLemmas(for rawWord: String) -> [String] {
        let word = cleanWord(rawWord)
        guard !word.isEmpty else { return [] }

        var candidates: [String] = [word]
        var seen: Set<String> = [word]

        func appendCandidate(_ value: String) {
            guard value.count >= 2, seen.insert(value).inserted else { return }
            candidates.append(value)
        }

        // Common Javanese suffixes: -e, -ne, -ku, -mu, -an, -ake, -ke, -en, -i, -na
        let suffixes = ["ipun", "ake", "ane", "ne", "ku", "mu", "an", "ke", "en", "na", "e", "i"]
        for suffix in suffixes where word.hasSuffix(suffix) && word.count > suffix.count + 2 {
            let stem = String(word.dropLast(suffix.count))
            appendCandidate(stem)
        }

        // Common Javanese prefixes: ng-, ny-, m-, n-, di-, ke-, tak-, kok-, dak-
        let directPrefixes = ["tak", "kok", "dak", "di", "ke", "ng", "ny", "m", "n"]
        let baseList = candidates
        for candidate in baseList {
            for prefix in directPrefixes where candidate.hasPrefix(prefix) && candidate.count > prefix.count + 2 {
                let rest = String(candidate.dropFirst(prefix.count))
                appendCandidate(rest)
                // Nasal mutations: ng->k, ny->s/c, m->p/b/w, n->t/d
                if prefix == "ng" { appendCandidate("k" + rest) }
                if prefix == "ny" {
                    appendCandidate("s" + rest)
                    appendCandidate("c" + rest)
                }
                if prefix == "m" {
                    appendCandidate("p" + rest)
                    appendCandidate("w" + rest)
                }
                if prefix == "n" {
                    appendCandidate("t" + rest)
                }
            }
        }

        return candidates
    }
}

/// Group the learner's own words by the first completed lesson that taught each one.
nonisolated struct VocabularyGroup: Identifiable {
    let id: String?
    let title: String?
    let entries: [DictionaryEntry]

    static func sections(entries: [DictionaryEntry], progress: UserProgress, course: LearningCourse) -> [Self] {
        let completed = course.units.flatMap(\.lessons).compactMap { lesson in
            progress.lessonProgress[lesson.id].map { (lesson, $0.completedAt) }
        }.sorted { $0.1 < $1.1 }
        var remaining = Dictionary(entries.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var groups: [Self] = []
        for (lesson, _) in completed {
            var lessonEntries: [DictionaryEntry] = []
            for challenge in lesson.challenges {
                if let word = challenge.wordToLearn {
                    let key = word.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                    if let hit = remaining.removeValue(forKey: key) {
                        lessonEntries.append(hit)
                    }
                }
                for senseId in challenge.resolvedAssessedSenseIds {
                    if let sense = VocabularyCatalog.sense(for: senseId) {
                        let key = sense.dictionaryWord.lowercased()
                        if let hit = remaining.removeValue(forKey: key) {
                            lessonEntries.append(hit)
                        }
                    }
                }
            }
            if !lessonEntries.isEmpty {
                groups.append(Self(id: lesson.id, title: lesson.title, entries: lessonEntries))
            }
        }
        groups.reverse()
        // Words from older or offline courses survive a change in the available curriculum.
        if !remaining.isEmpty {
            groups.append(Self(id: nil, title: groups.isEmpty ? nil : "Kata lainnya",
                               entries: entries.reversed().filter { remaining[$0.id] != nil }))
        }
        return groups
    }
}
