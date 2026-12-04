import Foundation

/// Fast, offline Javanese–Indonesian dictionary backed by `kamus_jawa_indo.json`.
/// Powers both the Kamus tab and instant tap-word lookup inside Ngobrol chat bubbles.
@Observable
final class DictionaryStore {
    private(set) var entries: [DictionaryEntry] = []
    private(set) var bookmarkedWords: Set<String> = []
    private(set) var isLoaded = false

    private var indexByWord: [String: DictionaryEntry] = [:]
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
        // Deduplicate by lowercase word while keeping alphabetical order.
        var map: [String: DictionaryEntry] = [:]
        map.reserveCapacity(decoded.count)
        for entry in decoded {
            let key = entry.word.lowercased()
            if map[key] == nil {
                map[key] = entry
            }
        }
        self.indexByWord = map
        self.entries = map.values.sorted {
            $0.word.localizedCaseInsensitiveCompare($1.word) == .orderedAscending
        }
        self.isLoaded = true
    }

    // MARK: - Search & Filter

    func filteredEntries(query: String, filter: DictionaryFilter) -> [DictionaryEntry] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        let base: [DictionaryEntry]
        switch filter {
        case .all:
            base = entries
        case .ngoko:
            base = entries.filter { !$0.isKrama }
        case .krama:
            base = entries.filter { $0.isKrama }
        case .kataKerja:
            base = entries.filter { $0.labels.contains { $0.lowercased() == "kata kerja" } }
        case .kataBenda:
            base = entries.filter { $0.labels.contains { $0.lowercased() == "kata benda" } }
        case .kataSifat:
            base = entries.filter { $0.labels.contains { $0.lowercased() == "kata sifat" } }
        case .bookmarked:
            base = entries.filter { isBookmarked($0) }
        }

        guard !trimmed.isEmpty else { return base }

        var exact: [DictionaryEntry] = []
        var prefix: [DictionaryEntry] = []
        var contains: [DictionaryEntry] = []

        for entry in base {
            let w = entry.word.lowercased()
            let d = entry.definition.lowercased()
            if w == trimmed {
                exact.append(entry)
            } else if w.hasPrefix(trimmed) {
                prefix.append(entry)
            } else if w.contains(trimmed) || d.contains(trimmed) {
                contains.append(entry)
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
            if let hit = indexByWord[candidate] {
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
