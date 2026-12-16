import Foundation

/// Fast, offline Javanese–Indonesian dictionary backed by `kamus_jawa_indo.json`.
/// Powers both the Kamus tab and instant tap-word lookup inside Ngobrol chat bubbles.
@Observable
final class DictionaryStore {
    private(set) var entries: [DictionaryEntry] = []
    private(set) var bookmarkedWords: Set<String> = []
    private(set) var isLoaded = false

    private var indexByWord: [String: [DictionaryEntry]] = [:]
    private let defaults: UserDefaults
    private let bookmarksKey = "adibasa.v2.kamus.bookmarks"

    init(defaults: UserDefaults = .standard, bundle: Bundle = .main) {
        self.defaults = defaults
        if let saved = defaults.stringArray(forKey: bookmarksKey) {
            self.bookmarkedWords = Set(saved.map { $0.lowercased() })
        }
        loadFromBundle(bundle)
    }

    /// Testable initializer accepting preloaded entries directly.
    init(entries: [DictionaryEntry], defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let saved = defaults.stringArray(forKey: bookmarksKey) {
            self.bookmarkedWords = Set(saved.map { $0.lowercased() })
        }
        setEntries(entries)
    }

    func loadFromBundle(_ bundle: Bundle = .main) {
        guard !isLoaded else { return }
        let url =
            bundle.url(forResource: "kamus_jawa_indo", withExtension: "json", subdirectory: "Resources/Data")
            ?? bundle.url(forResource: "kamus_jawa_indo", withExtension: "json", subdirectory: "Data")
            ?? bundle.url(forResource: "kamus_jawa_indo", withExtension: "json")

        guard let url,
              let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode([DictionaryEntry].self, from: data) else {
            return
        }
        setEntries(decoded)
    }

    private func setEntries(_ decoded: [DictionaryEntry]) {
        // Keep the original ordering of senses, including their examples and register.
        indexByWord = Dictionary(grouping: decoded, by: \.id)
        entries = indexByWord.values.compactMap(\.first).sorted {
            $0.word.localizedCaseInsensitiveCompare($1.word) == .orderedAscending
        }
        self.isLoaded = true
    }

    // MARK: - Search & Filter

    func meanings(of entry: DictionaryEntry) -> [DictionaryEntry] {
        indexByWord[entry.id] ?? [entry]
    }

    /// Progress can include phrases or newer course content missing from the offline dictionary.
    func learnedEntries(for words: [String]) -> [DictionaryEntry] {
        var seen = Set<String>()
        return words.compactMap { raw in
            let word = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            let key = word.lowercased()
            guard !word.isEmpty, seen.insert(key).inserted else { return nil }
            return indexByWord[key]?.first
                ?? DictionaryEntry(word: word, definition: "", labels: [], exampleSentence: "")
        }
    }

    func filteredEntries(query: String, filter: DictionaryFilter, in collection: [DictionaryEntry]? = nil) -> [DictionaryEntry] {
        let source = collection ?? entries
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if term.isEmpty && filter == .all { return source }

        func matches(_ entry: DictionaryEntry) -> Bool {
            switch filter {
            case .all: true
            case .ngoko: !entry.definition.isEmpty && !entry.isKrama
            case .krama: entry.isKrama
            case .bookmarked: isBookmarked(entry)
            case .kataKerja, .kataBenda, .kataSifat:
                entry.labels.contains { $0.caseInsensitiveCompare(filter.rawValue) == .orderedSame }
            }
        }

        var exact: [DictionaryEntry] = []
        var prefix: [DictionaryEntry] = []
        var contains: [DictionaryEntry] = []
        for entry in source {
            let word = entry.id
            let wordMatches = term.isEmpty || word.contains(term)
            guard let match = meanings(of: entry).first(where: {
                matches($0) && (wordMatches || $0.definition.lowercased().contains(term))
            }) else { continue }
            if word == term {
                exact.append(match)
            } else if word.hasPrefix(term) {
                prefix.append(match)
            } else {
                contains.append(match)
            }
        }
        return exact + prefix + contains
    }

    // MARK: - Instant Tap-Word Lookup

    struct LookupResult: Hashable, Sendable {
        let queriedWord: String
        let exactMatch: DictionaryEntry?
        let relatedMatches: [DictionaryEntry]
    }

    func lookup(word rawWord: String) -> LookupResult {
        let candidates = JavaneseWordTokenizer.candidateLemmas(for: rawWord)
        for candidate in candidates {
            if let hit = indexByWord[candidate]?.first {
                let related = entries.filter {
                    let lower = $0.word.lowercased()
                    return lower != hit.word.lowercased() && lower.hasPrefix(candidate)
                }.prefix(4)
                return LookupResult(
                    queriedWord: rawWord,
                    exactMatch: hit,
                    relatedMatches: Array(related)
                )
            }
        }

        let clean = JavaneseWordTokenizer.cleanWord(rawWord)
        let fuzzy: [DictionaryEntry]
        if clean.count >= 3 {
            fuzzy = Array(
                entries.filter {
                    let lower = $0.word.lowercased()
                    return lower.hasPrefix(clean.prefix(3)) || lower.contains(clean)
                }.prefix(5)
            )
        } else {
            fuzzy = []
        }

        return LookupResult(queriedWord: rawWord, exactMatch: nil, relatedMatches: fuzzy)
    }

    /// Quick O(1) check used by chat text views to subtly underline known Kamus words.
    func containsWord(_ rawWord: String) -> Bool {
        for candidate in JavaneseWordTokenizer.candidateLemmas(for: rawWord) {
            if indexByWord[candidate] != nil {
                return true
            }
        }
        return false
    }

    // MARK: - Word of the Day

    func wordOfTheDay(for date: Date = Date(), calendar: Calendar = .current) -> DictionaryEntry? {
        guard !entries.isEmpty else { return nil }
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        let seed = (comps.year ?? 2026) * 10_000 + (comps.month ?? 1) * 100 + (comps.day ?? 1)
        let index = abs(seed &* 2654435761) % entries.count
        return entries[index]
    }

    // MARK: - Bookmarks

    func isBookmarked(_ entry: DictionaryEntry) -> Bool {
        bookmarkedWords.contains(entry.word.lowercased())
    }

    func toggleBookmark(_ entry: DictionaryEntry) {
        let key = entry.word.lowercased()
        if bookmarkedWords.contains(key) {
            bookmarkedWords.remove(key)
        } else {
            bookmarkedWords.insert(key)
        }
        defaults.set(Array(bookmarkedWords).sorted(), forKey: bookmarksKey)
    }
}
