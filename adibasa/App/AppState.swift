import Foundation
import SwiftUI
import UIKit

enum AppTab: Hashable {
    case ngobrol
    case belajar
    case kamus
    case profil
}

nonisolated struct GuidedPracticeRequest: Identifiable, Hashable, Sendable {
    let id = UUID()
    let senseId: String
    let partnerPersonaId: String
    let source: LearningEvidenceSource

    init(senseId: String, partnerPersonaId: String? = nil, source: LearningEvidenceSource = .guidedNgobrol) {
        self.senseId = senseId
        self.partnerPersonaId = partnerPersonaId
            ?? VocabularyCatalog.sense(for: senseId)?.practiceCard?.partnerPersonaId
            ?? "char_wulan"
        self.source = source
    }
}

/// Central root state for Adibasa v2.
/// Local-first by design: works immediately without login, with optional Firebase cloud sync.
@Observable
final class AppState {
    var selectedTab: AppTab = .ngobrol
    var pendingChatDraft: String?
    var cafePractice: CafeLesson.Reply?
    var guidedPractice: GuidedPracticeRequest?
    private(set) var learningCourse = LearningCourse.starter
    private(set) var loadingCourse = false
    private var courseLoaded = false

    func loadCourseIfNeeded(refresh: Bool = false) async {
        guard !loadingCourse, refresh || !courseLoaded else { return }
        loadingCourse = true
        defer { loadingCourse = false }
        let course = await firestoreService.loadLearningCourse()
        guard !Task.isCancelled else { return }
        courseLoaded = true
        if !course.isOffline {
            let candidate = course.includingCafe()
            let hasAnyCatalog = candidate.units.contains { $0.hasMasteryCatalog }
            if !hasAnyCatalog || CurriculumValidator.validate(course: candidate, dictionaryEntries: dictionaryStore.entries).isValid {
                learningCourse = candidate
            }
        }
    }

    let authService: AuthService
    let firestoreService: FirestoreService
    let localProgressStore: LocalProgressStore
    let dictionaryStore: DictionaryStore
    let personaStore: PersonaStore
    let chatStore: ChatStore
    let soundManager: SoundManager
    let modelManager: ModelManager
    let lmEngine: AdibasaLMEngine

    private(set) var isSyncingAccount = false
    private(set) var syncErrorMessage: String?
    private var memoryWarningObserver: NSObjectProtocol?
    private var backgroundObserver: NSObjectProtocol?

    init() {
        self.authService = AuthService()
        self.firestoreService = FirestoreService()
        self.localProgressStore = LocalProgressStore()
        self.dictionaryStore = DictionaryStore()
        self.personaStore = PersonaStore()
        self.chatStore = ChatStore()
        self.soundManager = SoundManager()
        self.modelManager = ModelManager()
        self.lmEngine = AdibasaLMEngine()

        registerLifecycleObservers()

        if authService.isSignedIn {
            Task { await syncSignedInUser() }
        }
    }

    deinit {
        if let memoryWarningObserver {
            NotificationCenter.default.removeObserver(memoryWarningObserver)
        }
        if let backgroundObserver {
            NotificationCenter.default.removeObserver(backgroundObserver)
        }
    }

    var currentUser: AppUser {
        localProgressStore.user
    }

    var isSignedIn: Bool {
        authService.isSignedIn
    }

    // MARK: - Cross-Tab Bridge ("Latih di Ngobrol" from Kamus & Belajar)

    func practiceWordInNgobrol(_ entry: DictionaryEntry) {
        if let goal = CafeLesson.practice(for: entry.id) {
            cafePractice = goal
            selectedTab = .ngobrol
            Haptics.light()
            return
        }
        if let sense = dictionaryStore.resolvedSense(for: entry), sense.practiceCard != nil {
            guidedPractice = GuidedPracticeRequest(senseId: sense.id)
            selectedTab = .ngobrol
            Haptics.light()
            return
        }
        let meaning = entry.definition.isEmpty ? "" : " (\(entry.definition))"
        pendingChatDraft = "Rek, ajari aku nganggo tembung \"\(entry.word)\"\(meaning) ing obrolan sedina-dina dong!"
        selectedTab = .ngobrol
        Haptics.light()
    }

    func startGuidedPractice(senseId: String, partnerPersonaId: String? = nil) {
        guard VocabularyCatalog.sense(for: senseId)?.practiceCard != nil else { return }
        guidedPractice = GuidedPracticeRequest(senseId: senseId, partnerPersonaId: partnerPersonaId)
        selectedTab = .ngobrol
        Haptics.light()
    }

    // MARK: - Progress, Mastery Evidence & Profile Updates

    @discardableResult
    func recordLearningEvidence(_ event: LearningEvidenceEvent) -> UserProgress {
        let updated = localProgressStore.recordEvidence(event, course: learningCourse)
        if let uid = authService.uid {
            Task {
                try? await firestoreService.writeMasterySnapshot(uid: uid, progress: updated)
            }
        }
        return updated
    }

    func recordUnrecognizedReply(senseId: String, activityId: String, replyText: String) {
        localProgressStore.recordUnrecognizedReply(senseId: senseId, activityId: activityId, replyText: replyText)
    }

    @discardableResult
    func completeLesson(
        lessonId: String,
        correctCount: Int,
        totalCount: Int,
        learnedWords: [String]
    ) -> ProgressUpdateOutcome {
        let stars = ProgressCalculator.starsForAccuracy(correctCount: correctCount, totalCount: totalCount)
        let outcome = localProgressStore.recordLessonCompletion(
            lessonId: lessonId,
            earnedStars: stars,
            learnedWords: learnedWords,
            course: learningCourse
        )

        if let uid = authService.uid {
            Task {
                try? await firestoreService.writeLessonCompletion(
                    uid: uid,
                    lessonId: lessonId,
                    outcome: outcome
                )
            }
        }
        return outcome
    }

    func updateMascot(_ mascot: PersonaCharacter) {
        localProgressStore.updateMascot(mascot)
        if let uid = authService.uid {
            let outfit = localProgressStore.user.mascotOutfit
            Task { try? await firestoreService.updateMascotWardrobe(uid: uid, persona: mascot, outfit: outfit) }
        }
    }

    func updateMascotWardrobe(mascot: PersonaCharacter, outfit: MascotOutfit) {
        localProgressStore.updateMascotAndOutfit(persona: mascot, outfit: outfit)
        if let uid = authService.uid {
            Task { try? await firestoreService.updateMascotWardrobe(uid: uid, persona: mascot, outfit: outfit) }
        }
    }

    func updateDisplayName(_ name: String) {
        localProgressStore.updateDisplayName(name)
        if let uid = authService.uid {
            Task {
                try? await authService.updateDisplayName(name)
                try? await firestoreService.updateDisplayName(uid: uid, displayName: name)
            }
        }
    }

    // MARK: - Optional Cloud Account Sync

    func syncSignedInUser() async {
        guard let uid = authService.uid else { return }
        isSyncingAccount = true
        syncErrorMessage = nil
        defer { isSyncingAccount = false }

        do {
            let synced = try await firestoreService.createOrSyncUserDocument(
                uid: uid,
                email: authService.email,
                displayName: authService.displayName ?? localProgressStore.user.displayName,
                persona: localProgressStore.user.personaCharacter,
                outfit: localProgressStore.user.mascotOutfit,
                localProgress: localProgressStore.user.progress
            )
            localProgressStore.replaceWithSyncedUser(synced)
        } catch {
            syncErrorMessage = error.localizedDescription
        }
    }

    func signOutToGuest() {
        try? authService.signOut()
        localProgressStore.revertToGuestPreservingProgress()
    }

    func deleteCloudAccount() async throws {
        if let uid = authService.uid {
            try? await firestoreService.deleteUser(uid: uid)
        }
        try await authService.deleteAccount()
        localProgressStore.revertToGuestPreservingProgress()
    }

    // MARK: - RAM Hygiene (Memory Warning & Background Unload)

    private func registerLifecycleObservers() {
        let engine = lmEngine
        memoryWarningObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification,
            object: nil,
            queue: .main
        ) { _ in
            Task { await engine.unload() }
        }

        backgroundObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didEnterBackgroundNotification,
            object: nil,
            queue: .main
        ) { _ in
            Task { await engine.unload() }
        }
    }
}
