import SwiftUI
import Testing
import UIKit
@testable import adibasa

@MainActor
struct DesignReviewTests {
    @Test("Completing a matching set earns credit even after retries", arguments: [0, 1, 2, 5])
    func matchingFeedback(retries: Int) {
        let result = ChallengeRunnerView.FeedbackState.completedMatching(retries: retries)
        #expect(result.isCorrect)
        if retries > 0 { #expect(result.detail.contains("\(retries) kali")) }
    }

    @Test("All bundled meanings survive indexing, including homonyms")
    func bundledMeanings() throws {
        let store = DictionaryStore()
        #expect(store.entries.count == Set(store.entries.map(\.id)).count)
        let url = try #require(Bundle.main.url(forResource: "kamus_jawa_indo", withExtension: "json")
            ?? Bundle.main.url(forResource: "kamus_jawa_indo", withExtension: "json", subdirectory: "Data")
            ?? Bundle.main.url(forResource: "kamus_jawa_indo", withExtension: "json", subdirectory: "Resources/Data"))
        let original = try JSONDecoder().decode([DictionaryEntry].self, from: Data(contentsOf: url))
        let restored = store.entries.flatMap { store.meanings(of: $0) }
        #expect(restored.count == original.count)
        #expect(Set(restored) == Set(original))

        let entry = try #require(store.filteredEntries(query: "bahan pakaian", filter: .all).first { $0.id == "bakal" })
        #expect(entry.definition == "bahan pakaian")
        #expect(store.meanings(of: entry).map(\.definition) == ["akan", "bahan pakaian"])
        let bong = try #require(store.lookup(word: "bong").exactMatch)
        #expect(store.meanings(of: bong).count == 3)
    }

    @Test("Sense filters use the same meaning as the query, while bookmarks cover the whole word")
    func senseFiltering() {
        let key = "adibasa.tests.\(UUID())"
        let defaults = UserDefaults(suiteName: key)!
        defer { defaults.removePersistentDomain(forName: key) }
        let a = DictionaryEntry(word: "bakal", definition: "akan", labels: ["kata keterangan"], exampleSentence: "")
        let b = DictionaryEntry(word: "bakal", definition: "bahan pakaian", labels: ["kata benda"], exampleSentence: "")
        let store = DictionaryStore(entries: [a, b], defaults: defaults)
        #expect(store.filteredEntries(query: "akan", filter: .kataBenda).isEmpty)
        #expect(store.filteredEntries(query: "bakal", filter: .kataBenda) == [b])
        store.toggleBookmark(a)
        #expect(store.filteredEntries(query: "pakaian", filter: .bookmarked) == [b])
        store.toggleBookmark(b)
        #expect(!store.isBookmarked(a))
    }

    @Test("Opaque reading and action colors meet 4.5 to 1 in both appearances")
    func contrast() throws {
        let pairs: [(Color, Color)] = [
            (AdibasaTheme.onAction, AdibasaTheme.brandGreen),
            (AdibasaTheme.successText, AdibasaTheme.successBackground),
            (AdibasaTheme.destructiveText, AdibasaTheme.destructiveBg)
        ] + [AdibasaTheme.brandBrown, AdibasaTheme.secondaryInk, AdibasaTheme.brandGreen,
             AdibasaTheme.brandGreenDark].flatMap { ink in
            [(ink, AdibasaTheme.surfaceCard), (ink, AdibasaTheme.surfaceCream)]
        }
        for mode in [UIUserInterfaceStyle.light, .dark] {
            let traits = UITraitCollection(userInterfaceStyle: mode)
            for (ink, surface) in pairs {
                let a = try luminance(ink, traits: traits)
                let b = try luminance(surface, traits: traits)
                let ratio = (max(a, b) + 0.05) / (min(a, b) + 0.05)
                #expect(ratio >= 4.5, "\(ink) over \(surface) in \(mode.rawValue)")
            }
        }
    }

    private func luminance(_ color: Color, traits: UITraitCollection) throws -> CGFloat {
        let rgb = UIColor(color).resolvedColor(with: traits)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, alpha: CGFloat = 0
        try #require(rgb.getRed(&r, green: &g, blue: &b, alpha: &alpha))
        #expect(alpha == 1)
        func linear(_ value: CGFloat) -> CGFloat {
            value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
    }
}
