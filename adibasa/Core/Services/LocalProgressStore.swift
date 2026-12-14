import Foundation

/// Local-first persistence for Guest profile, mascot, and learning progress.
/// Guarantees zero login wall while seamlessly syncing when Firebase Auth is used.
@Observable
final class LocalProgressStore {
    private let defaults: UserDefaults
    private let userKey = "adibasa.v2.localUser"

    private(set) var user: AppUser

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: userKey),
           let decoded = try? JSONDecoder().decode(AppUser.self, from: data) {
            self.user = decoded
        } else {
            self.user = .guest()
        }
    }

    func updateDisplayName(_ name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        user.displayName = trimmed
        persist()
    }

    func updateMascot(_ persona: PersonaCharacter) {
        user.personaCharacter = persona
        persist()
    }

    func updateMascotOutfit(_ outfit: MascotOutfit) {
        user.mascotOutfit = outfit
        persist()
    }

    func updateMascotAndOutfit(persona: PersonaCharacter, outfit: MascotOutfit) {
        user.personaCharacter = persona
        user.mascotOutfit = outfit
        persist()
    }

    @discardableResult
    func recordLessonCompletion(
        lessonId: String,
        earnedStars: Int,
        learnedWords: [String],
        now: Date = Date()
    ) -> ProgressUpdateOutcome {
        let outcome = ProgressCalculator.applyLessonCompletion(
            current: user.progress,
            lessonId: lessonId,
            earnedStars: earnedStars,
            learnedWords: learnedWords,
            now: now
        )
        user.progress = outcome.updatedProgress
        persist()
        return outcome
    }

    func replaceWithSyncedUser(_ synced: AppUser) {
        user = synced
        persist()
    }

    func revertToGuestPreservingProgress() {
        var guest = AppUser.guest()
        guest.displayName = user.displayName
        guest.personaCharacter = user.personaCharacter
        guest.mascotOutfit = user.mascotOutfit
        guest.progress = user.progress
        user = guest
        persist()
    }

    func resetLocalProgress() {
        user = .guest()
        persist()
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(user) {
            defaults.set(data, forKey: userKey)
        }
    }
}
