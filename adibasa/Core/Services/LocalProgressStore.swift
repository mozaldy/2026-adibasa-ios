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
           var decoded = try? JSONDecoder().decode(AppUser.self, from: data) {
            let migrated = ProgressCalculator.migrateLegacyProgress(decoded.progress)
            if migrated != decoded.progress {
                decoded.progress = migrated
                self.user = decoded
                persist()
            } else {
                self.user = decoded
            }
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
        course: LearningCourse? = nil,
        now: Date = Date()
    ) -> ProgressUpdateOutcome {
        let outcome = ProgressCalculator.applyLessonCompletion(
            current: user.progress,
            lessonId: lessonId,
            earnedStars: earnedStars,
            learnedWords: learnedWords,
            now: now
        )
        var updated = ProgressCalculator.migrateLegacyProgress(outcome.updatedProgress, now: now)
        if let course {
            updated = ProgressCalculator.updateCompletedUnits(in: updated, course: course, now: now)
        }
        user.progress = updated
        persist()
        return ProgressUpdateOutcome(
            updatedProgress: updated,
            lessonProgress: outcome.lessonProgress,
            starsDelta: outcome.starsDelta,
            streakIncremented: outcome.streakIncremented,
            newWordsAdded: outcome.newWordsAdded
        )
    }

    @discardableResult
    func recordEvidence(
        _ event: LearningEvidenceEvent,
        course: LearningCourse? = nil
    ) -> UserProgress {
        let updated = ProgressCalculator.recordEvidence(
            event,
            current: user.progress,
            course: course
        )
        guard updated != user.progress else { return user.progress }
        user.progress = updated
        persist()
        return updated
    }

    func recordUnrecognizedReply(senseId: String, activityId: String, replyText: String) {
        let trimmed = replyText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let report = UnrecognizedReplyReport(senseId: senseId, activityId: activityId, replyText: trimmed)
        user.progress.unrecognizedReplyReports.append(report)
        if user.progress.unrecognizedReplyReports.count > 200 {
            user.progress.unrecognizedReplyReports.removeFirst(user.progress.unrecognizedReplyReports.count - 200)
        }
        persist()
    }

    func replaceWithSyncedUser(_ synced: AppUser) {
        var next = synced
        next.progress = ProgressCalculator.migrateLegacyProgress(next.progress)
        user = next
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
