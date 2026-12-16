import Foundation
import FirebaseFirestore

/// Firestore service preserving 100% compatibility with App Store v1.0 schema
/// (`sections` -> `units` -> `lessons`, `users/{uid}`) while fixing v1 progress bugs.
@Observable
final class FirestoreService {
    private let db: Firestore

    init(db: Firestore = Firestore.firestore()) {
        self.db = db
    }

    // MARK: - Users

    func userRef(uid: String) -> DocumentReference {
        db.collection("users").document(uid)
    }

    func loadUser(uid: String) async throws -> AppUser? {
        let snap = try await userRef(uid: uid).getDocument()
        guard snap.exists, let data = snap.data() else { return nil }
        return try Self.decodeAppUser(uid: uid, data: data)
    }

    func createOrSyncUserDocument(
        uid: String,
        email: String?,
        displayName: String,
        persona: PersonaCharacter,
        outfit: MascotOutfit,
        localProgress: UserProgress
    ) async throws -> AppUser {
        let ref = userRef(uid: uid)
        if let existing = try await loadUser(uid: uid) {
            let merged = ProgressCalculator.merge(local: localProgress, cloud: existing.progress)
            var updated = existing
            updated.progress = merged
            updated.lastLoginAt = Date()
            try await writeMergedProgress(uid: uid, progress: merged)
            try await ref.updateData(["last_login_at": FieldValue.serverTimestamp()])
            return updated
        }

        var payload: [String: Any] = [
            "uid": uid,
            "email": email ?? "",
            "display_name": displayName,
            "is_anonymous": false,
            "is_admin": false,
            "persona_character": persona.rawValue,
            "created_at": FieldValue.serverTimestamp(),
            "last_login_at": FieldValue.serverTimestamp(),
            "progress": Self.encodeProgressDictionary(localProgress),
        ]
        for (k, v) in outfit.firestoreFields {
            payload[k] = v
        }
        try await ref.setData(payload)
        return AppUser(
            uid: uid,
            email: email,
            displayName: displayName,
            isAnonymous: false,
            personaCharacter: persona,
            mascotOutfit: outfit,
            progress: localProgress
        )
    }

    func updatePersona(uid: String, persona: PersonaCharacter) async throws {
        try await userRef(uid: uid).updateData([
            "persona_character": persona.rawValue,
            "updated_at": FieldValue.serverTimestamp(),
        ])
    }

    func updateMascotWardrobe(uid: String, persona: PersonaCharacter, outfit: MascotOutfit) async throws {
        var updates: [String: Any] = [
            "persona_character": persona.rawValue,
            "updated_at": FieldValue.serverTimestamp(),
        ]
        for (k, v) in outfit.firestoreFields {
            updates[k] = v
        }
        try await userRef(uid: uid).updateData(updates)
    }

    func updateDisplayName(uid: String, displayName: String) async throws {
        try await userRef(uid: uid).updateData([
            "display_name": displayName,
            "updated_at": FieldValue.serverTimestamp(),
        ])
    }

    func deleteUser(uid: String) async throws {
        try await userRef(uid: uid).delete()
    }

    /// Writes bug-fixed lesson completion back to `users/{uid}`:
    /// - Preserves best star count per lesson
    /// - Only adds positive star delta to `total_stars`
    /// - Uses calendar-day streak computed by `ProgressCalculator`
    func writeLessonCompletion(
        uid: String,
        lessonId: String,
        outcome: ProgressUpdateOutcome
    ) async throws {
        let ref = userRef(uid: uid)
        let lp = outcome.lessonProgress
        let progressKey = "progress.lesson_progress.\(lessonId)"

        var updates: [String: Any] = [
            progressKey: [
                "stars": lp.stars,
                "completed_at": Timestamp(date: lp.completedAt),
                "last_attempt_at": Timestamp(date: lp.lastAttemptAt),
                "attempt_count": lp.attemptCount,
            ],
            "progress.total_stars": outcome.updatedProgress.totalStars,
            "progress.current_streak": outcome.updatedProgress.currentStreak,
            "progress.highest_streak": outcome.updatedProgress.highestStreak,
            "progress.last_activity_date": FieldValue.serverTimestamp(),
        ]

        if !outcome.newWordsAdded.isEmpty {
            updates["progress.learned_words"] = FieldValue.arrayUnion(outcome.newWordsAdded)
        }
        if !outcome.updatedProgress.senseProgress.isEmpty {
            updates["progress.sense_progress"] = Self.encodeSenseProgressDictionary(outcome.updatedProgress.senseProgress)
        }
        if !outcome.updatedProgress.completedUnits.isEmpty {
            updates["progress.completed_units"] = Self.encodeCompletedUnitsDictionary(outcome.updatedProgress.completedUnits)
        }

        try await ref.updateData(updates)
    }

    func writeMasterySnapshot(uid: String, progress: UserProgress) async throws {
        var updates: [String: Any] = [
            "progress.sense_progress": Self.encodeSenseProgressDictionary(progress.senseProgress),
            "progress.completed_units": Self.encodeCompletedUnitsDictionary(progress.completedUnits),
            "progress.evidence_events": Self.encodeEvidenceEventsArray(progress.evidenceEvents),
            "progress.learned_words": progress.learnedWords,
            "updated_at": FieldValue.serverTimestamp(),
        ]
        if !progress.legacyUnresolvedWords.isEmpty {
            updates["progress.legacy_unresolved_words"] = progress.legacyUnresolvedWords
        }
        try await userRef(uid: uid).updateData(updates)
    }

    func writeMergedProgress(uid: String, progress: UserProgress) async throws {
        try await userRef(uid: uid).updateData([
            "progress": Self.encodeProgressDictionary(progress),
            "updated_at": FieldValue.serverTimestamp(),
        ])
    }

    // MARK: - Curriculum (`sections` -> `units` -> `lessons`)

    func loadLearningCourse() async -> LearningCourse {
        // The local Firestore cache may contain only previously visited units.
        // Require complete server reads before replacing the bundled route.
        await LearningCourseLoader(
            sections: { try await self.loadSections(source: .server) },
            units: { try await self.loadUnits(sectionId: $0.id, source: .server) },
            lessons: { section, unit in
                try await self.loadLessons(
                    sectionId: section.id, sectionOrder: section.order,
                    unitId: unit.id, unitOrder: unit.order, source: .server
                )
            }
        ).load()
    }

    func loadSections(source: FirestoreSource = .default) async throws -> [LearningSection] {
        let snap = try await db.collection("sections").order(by: "order").getDocuments(source: source)
        return snap.documents.map { LearningSection.decode(documentId: $0.documentID, data: $0.data()) }
    }

    func loadUnits(sectionId: String, source: FirestoreSource = .default) async throws -> [LearningUnit] {
        let snap = try await db.collection("sections").document(sectionId)
            .collection("units").order(by: "order").getDocuments(source: source)
        return snap.documents.map { LearningUnit.decode(documentId: $0.documentID, data: $0.data()) }
    }

    func loadLessons(
        sectionId: String,
        sectionOrder: Int,
        unitId: String,
        unitOrder: Int,
        source: FirestoreSource = .default
    ) async throws -> [Lesson] {
        let snap = try await db.collection("sections").document(sectionId)
            .collection("units").document(unitId)
            .collection("lessons").order(by: "order").getDocuments(source: source)
        return snap.documents.map {
            Lesson.decode(
                documentId: $0.documentID,
                sectionOrder: sectionOrder,
                unitOrder: unitOrder,
                data: $0.data()
            )
        }
    }

    // MARK: - Encoding / Decoding Helpers

    nonisolated static func encodeProgressDictionary(_ progress: UserProgress) -> [String: Any] {
        var lessonMap: [String: Any] = [:]
        for (id, lp) in progress.lessonProgress {
            lessonMap[id] = [
                "stars": lp.stars,
                "completed_at": Timestamp(date: lp.completedAt),
                "last_attempt_at": Timestamp(date: lp.lastAttemptAt),
                "attempt_count": lp.attemptCount,
            ]
        }
        var dict: [String: Any] = [
            "current_streak": progress.currentStreak,
            "highest_streak": progress.highestStreak,
            "total_stars": progress.totalStars,
            "lesson_progress": lessonMap,
            "learned_words": progress.learnedWords,
        ]
        if let last = progress.lastActivityDate {
            dict["last_activity_date"] = Timestamp(date: last)
        }
        if !progress.senseProgress.isEmpty {
            dict["sense_progress"] = encodeSenseProgressDictionary(progress.senseProgress)
        }
        if !progress.completedUnits.isEmpty {
            dict["completed_units"] = encodeCompletedUnitsDictionary(progress.completedUnits)
        }
        if !progress.evidenceEvents.isEmpty {
            dict["evidence_events"] = encodeEvidenceEventsArray(progress.evidenceEvents)
        }
        if !progress.legacyUnresolvedWords.isEmpty {
            dict["legacy_unresolved_words"] = progress.legacyUnresolvedWords
        }
        return dict
    }

    nonisolated static func encodeSenseProgressDictionary(_ map: [String: SenseMasteryRecord]) -> [String: Any] {
        var out: [String: Any] = [:]
        for (senseId, record) in map {
            var item: [String: Any] = [
                "sense_id": record.senseId,
                "exposure_count": record.exposureCount,
                "supported_attempts": record.supportedAttempts,
                "supported_successes": record.supportedSuccesses,
                "unaided_comprehension_contexts": record.unaidedComprehensionContexts,
                "unaided_production_contexts": record.unaidedProductionContexts,
                "needs_retry": record.needsRetry,
                "review_interval_days": record.reviewIntervalDays,
            ]
            if let d = record.introducedAt { item["introduced_at"] = Timestamp(date: d) }
            if let d = record.lastAttemptAt { item["last_attempt_at"] = Timestamp(date: d) }
            if let d = record.lastUnaidedSuccessAt { item["last_unaided_success_at"] = Timestamp(date: d) }
            if let d = record.lastMissedAt { item["last_missed_at"] = Timestamp(date: d) }
            if let d = record.nextReviewAt { item["next_review_at"] = Timestamp(date: d) }
            if let d = record.masteredAt { item["mastered_at"] = Timestamp(date: d) }
            out[senseId] = item
        }
        return out
    }

    nonisolated static func encodeCompletedUnitsDictionary(_ map: [String: UnitCompletionRecord]) -> [String: Any] {
        var out: [String: Any] = [:]
        for (unitKey, rec) in map {
            out[unitKey] = [
                "unit_key": rec.unitKey,
                "catalog_revision": rec.catalogRevision,
                "completed_at": Timestamp(date: rec.completedAt),
                "earned_via_legacy": rec.earnedViaLegacy,
            ]
        }
        return out
    }

    nonisolated static func encodeEvidenceEventsArray(_ events: [LearningEvidenceEvent]) -> [[String: Any]] {
        events.suffix(250).map { ev in
            [
                "id": ev.id,
                "sense_id": ev.senseId,
                "activity_id": ev.activityId,
                "context_id": ev.contextId,
                "skill": ev.skill.rawValue,
                "first_attempt_correct": ev.firstAttemptCorrect,
                "hint_used": ev.hintUsed,
                "lookup_used": ev.lookupUsed,
                "visual_cue_revealed": ev.visualCueRevealed,
                "retry_count": ev.retryCount,
                "timestamp": Timestamp(date: ev.timestamp),
                "content_revision": ev.contentRevision,
                "source": ev.source.rawValue,
            ]
        }
    }

    nonisolated static func decodeAppUser(uid: String, data: [String: Any]) throws -> AppUser {
        var json: [String: Any] = [:]
        for (k, v) in data {
            json[k] = sanitize(value: v)
        }
        json["uid"] = uid
        let raw = try JSONSerialization.data(withJSONObject: json, options: [])
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .millisecondsSince1970
        return try decoder.decode(AppUser.self, from: raw)
    }

    nonisolated private static func sanitize(value: Any) -> Any {
        if let ts = value as? Timestamp {
            return Int(ts.dateValue().timeIntervalSince1970 * 1000)
        }
        if let arr = value as? [Any] {
            return arr.map { sanitize(value: $0) }
        }
        if let dict = value as? [String: Any] {
            var out: [String: Any] = [:]
            for (k, v) in dict {
                out[k] = sanitize(value: v)
            }
            return out
        }
        return value
    }
}
