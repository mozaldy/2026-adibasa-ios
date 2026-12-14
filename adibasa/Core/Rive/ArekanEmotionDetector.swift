import Foundation

/// Lightweight, deterministic cue-to-emotion detector for streamed Arekan Javanese / Indonesian replies.
/// Maps text cues directly to `ChatStateMachine`'s `emotion` input (`0..4`) without altering the LLM prompt.
nonisolated enum ArekanEmotionDetector {
    private static let laughSubstrings = ["wkwk", "haha", "hehe", "hihi", "ngakak", "😂", "🤣"]
    private static let laughWords: Set<String> = ["lucu", "kocak", "ngakak", "gokil", "guyon"]

    private static let surprisedSubstrings = ["masa sih", "!!", "😮", "😲", "🤯"]
    private static let surprisedWords: Set<String> = ["wah", "lho", "loh", "waduh", "tenan", "tenanan", "serius", "buset", "astaga"]

    private static let curiousWords: Set<String> = ["opo", "apa", "piye", "sopo", "siapa", "ngendi", "ndi", "kenopo", "kenapa", "kok", "piro"]

    private static let happySubstrings = ["matur nuwun", "😊", "😄", "😁", "🙏", "🎉"]
    private static let happyWords: Set<String> = ["sip", "mantap", "mantep", "asik", "asyik", "seru", "enak", "seneng", "makasih", "suwun", "apik", "jos", "oke", "siap"]

    static func detect(from text: String) -> RiveEmotion {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .neutral }

        let lower = trimmed.lowercased()
        let words = extractWords(from: lower)

        // 1. Laugh (2)
        if laughSubstrings.contains(where: { lower.contains($0) }) || !words.isDisjoint(with: laughWords) {
            return .laugh
        }

        // 2. Surprised (4)
        let exclamationCount = trimmed.filter { $0 == "!" }.count
        if exclamationCount >= 2
            || surprisedSubstrings.contains(where: { lower.contains($0) })
            || !words.isDisjoint(with: surprisedWords) {
            return .surprised
        }

        // 3. Curious (3)
        if trimmed.hasSuffix("?") || trimmed.contains("?") || !words.isDisjoint(with: curiousWords) {
            return .curious
        }

        // 4. Happy (1)
        if happySubstrings.contains(where: { lower.contains($0) }) || !words.isDisjoint(with: happyWords) {
            return .happy
        }

        // 5. Neutral (0)
        return .neutral
    }

    private static func extractWords(from lowercased: String) -> Set<String> {
        let separators = CharacterSet.alphanumerics.inverted
        return Set(
            lowercased
                .components(separatedBy: separators)
                .filter { !$0.isEmpty }
        )
    }
}
