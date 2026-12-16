import Foundation
import Testing
@testable import adibasa

@MainActor
struct KamusTests {
    @Test("Every starter lesson contributes searchable vocabulary with real definitions")
    func starterVocabulary() throws {
        let store = DictionaryStore()
        let lessons = LearningCourse.starter.units.flatMap(\.lessons)
        var progress = UserProgress()
        #expect(store.learnedEntries(for: progress.learnedWords).isEmpty)
        for (index, lesson) in lessons.enumerated() {
            let words = lesson.taughtSenseIds.compactMap { VocabularyCatalog.sense(for: $0)?.dictionaryWord }
            progress = ProgressCalculator.applyLessonCompletion(
                current: progress, lessonId: lesson.id, earnedStars: 2, learnedWords: words,
                now: Date(timeIntervalSince1970: Double(index))
            ).updatedProgress
        }
        let first = try #require(lessons.first)
        let firstWords = first.taughtSenseIds.compactMap { VocabularyCatalog.sense(for: $0)?.dictionaryWord }
        let replay = ProgressCalculator.applyLessonCompletion(
            current: progress, lessonId: first.id, earnedStars: 3,
            learnedWords: firstWords
        )
        #expect(replay.newWordsAdded.isEmpty)
        let learned = store.learnedEntries(for: replay.updatedProgress.learnedWords)
        #expect(learned.count == progress.learnedWords.count)
        #expect(learned.allSatisfy { !$0.definition.isEmpty })
        let groups = VocabularyGroup.sections(entries: learned, progress: replay.updatedProgress, course: .starter)
        #expect(groups.last?.id == first.id)
        #expect(groups.last?.entries.map(\.word) == ["Piye kabare?", "apik", "awakmu"])
        #expect(store.filteredEntries(query: "terima kasih", filter: .all, in: learned).map(\.word) == ["matur nuwun"])
    }

    @Test("Learning, search and bookmarks remain independent for words with multiple senses")
    func collectionSearch() throws {
        let key = "adibasa.tests.\(UUID())"
        let defaults = try #require(UserDefaults(suiteName: key))
        defer { defaults.removePersistentDomain(forName: key) }
        let store = DictionaryStore(defaults: defaults)
        let saved = try #require(store.lookup(word: "omah").exactMatch)
        store.toggleBookmark(saved)
        let learned = store.learnedEntries(for: [" bakal ", "BAKAL", "", "piye"])
        #expect(learned.map(\.word) == ["bakal", "piye"])
        #expect(store.filteredEntries(query: "omah", filter: .all, in: learned).isEmpty)
        #expect(store.filteredEntries(query: "", filter: .bookmarked, in: learned).isEmpty)
        #expect(store.filteredEntries(query: "", filter: .bookmarked) == [saved])
        let second = try #require(store.filteredEntries(query: "pakaian", filter: .kataBenda, in: learned).first)
        #expect(second.definition == "bahan pakaian")
        store.toggleBookmark(second)
        #expect(store.filteredEntries(query: "", filter: .bookmarked, in: learned).map(\.word) == ["bakal"])
    }

    @Test("Missing definitions and older lessons never remove a word or invent a register")
    func missingEntries() {
        let store = DictionaryStore(entries: [])
        let progress = UserProgress(learnedWords: ["Matur nuwun"])
        let learned = store.learnedEntries(for: progress.learnedWords)
        let groups = VocabularyGroup.sections(entries: learned, progress: progress, course: .starter)
        #expect(groups.flatMap(\.entries).map(\.word) == ["Matur nuwun"])
        #expect(store.filteredEntries(query: "nuwun", filter: .all, in: learned) == learned)
        #expect(store.filteredEntries(query: "", filter: .ngoko, in: learned).isEmpty)
    }
}
