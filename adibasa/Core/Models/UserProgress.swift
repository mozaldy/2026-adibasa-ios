import Foundation

nonisolated struct UserProgress: Codable, Hashable, Sendable {
    var currentStreak: Int = 0
    var highestStreak: Int = 0
    var totalStars: Int = 0
    var lessonProgress: [String: LessonProgress] = [:]
    var learnedWords: [String] = []
    var lastActivityDate: Date? = nil
    var senseProgress: [String: SenseMasteryRecord] = [:]
    var evidenceEvents: [LearningEvidenceEvent] = []
    var completedUnits: [String: UnitCompletionRecord] = [:]
    var legacyUnresolvedWords: [String] = []
    var unrecognizedReplyReports: [UnrecognizedReplyReport] = []

    enum CodingKeys: String, CodingKey {
        case currentStreak = "current_streak"
        case highestStreak = "highest_streak"
        case totalStars = "total_stars"
        case lessonProgress = "lesson_progress"
        case learnedWords = "learned_words"
        case lastActivityDate = "last_activity_date"
        case senseProgress = "sense_progress"
        case evidenceEvents = "evidence_events"
        case completedUnits = "completed_units"
        case legacyUnresolvedWords = "legacy_unresolved_words"
        case unrecognizedReplyReports = "unrecognized_reply_reports"
    }

    init(
        currentStreak: Int = 0,
        highestStreak: Int = 0,
        totalStars: Int = 0,
        lessonProgress: [String: LessonProgress] = [:],
        learnedWords: [String] = [],
        lastActivityDate: Date? = nil,
        senseProgress: [String: SenseMasteryRecord] = [:],
        evidenceEvents: [LearningEvidenceEvent] = [],
        completedUnits: [String: UnitCompletionRecord] = [:],
        legacyUnresolvedWords: [String] = [],
        unrecognizedReplyReports: [UnrecognizedReplyReport] = []
    ) {
        self.currentStreak = currentStreak
        self.highestStreak = highestStreak
        self.totalStars = totalStars
        self.lessonProgress = lessonProgress
        self.learnedWords = learnedWords
        self.lastActivityDate = lastActivityDate
        self.senseProgress = senseProgress
        self.evidenceEvents = evidenceEvents
        self.completedUnits = completedUnits
        self.legacyUnresolvedWords = legacyUnresolvedWords
        self.unrecognizedReplyReports = unrecognizedReplyReports
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.currentStreak = try c.decodeIfPresent(Int.self, forKey: .currentStreak) ?? 0
        self.highestStreak = try c.decodeIfPresent(Int.self, forKey: .highestStreak) ?? 0
        self.totalStars = try c.decodeIfPresent(Int.self, forKey: .totalStars) ?? 0
        self.lessonProgress = try c.decodeIfPresent([String: LessonProgress].self, forKey: .lessonProgress) ?? [:]
        self.learnedWords = try c.decodeIfPresent([String].self, forKey: .learnedWords) ?? []
        self.lastActivityDate = try c.decodeIfPresent(Date.self, forKey: .lastActivityDate)
        self.senseProgress = try c.decodeIfPresent([String: SenseMasteryRecord].self, forKey: .senseProgress) ?? [:]
        self.evidenceEvents = try c.decodeIfPresent([LearningEvidenceEvent].self, forKey: .evidenceEvents) ?? []
        self.completedUnits = try c.decodeIfPresent([String: UnitCompletionRecord].self, forKey: .completedUnits) ?? [:]
        self.legacyUnresolvedWords = try c.decodeIfPresent([String].self, forKey: .legacyUnresolvedWords) ?? []
        self.unrecognizedReplyReports = try c.decodeIfPresent([UnrecognizedReplyReport].self, forKey: .unrecognizedReplyReports) ?? []
    }

    func masteryRecord(for senseId: String) -> SenseMasteryRecord {
        senseProgress[senseId] ?? SenseMasteryRecord(senseId: senseId)
    }

    func isSenseMastered(_ senseId: String) -> Bool {
        senseProgress[senseId]?.isMastered ?? false
    }

    func dueReviewSenseIds(at now: Date = Date()) -> [String] {
        senseProgress.values
            .filter { $0.isIntroduced && $0.isDueForReview(at: now) }
            .sorted { lhs, rhs in
                if lhs.needsRetry != rhs.needsRetry { return lhs.needsRetry }
                return (lhs.nextReviewAt ?? .distantPast) < (rhs.nextReviewAt ?? .distantPast)
            }
            .map(\.senseId)
    }
}

nonisolated struct LessonProgress: Codable, Hashable, Sendable {
    var stars: Int
    var completedAt: Date
    var lastAttemptAt: Date
    var attemptCount: Int

    enum CodingKeys: String, CodingKey {
        case stars
        case completedAt = "completed_at"
        case lastAttemptAt = "last_attempt_at"
        case attemptCount = "attempt_count"
    }

    init(stars: Int, completedAt: Date, lastAttemptAt: Date, attemptCount: Int) {
        self.stars = stars
        self.completedAt = completedAt
        self.lastAttemptAt = lastAttemptAt
        self.attemptCount = attemptCount
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.stars = try c.decodeIfPresent(Int.self, forKey: .stars) ?? 0
        self.completedAt = try c.decodeIfPresent(Date.self, forKey: .completedAt) ?? Date()
        self.lastAttemptAt = try c.decodeIfPresent(Date.self, forKey: .lastAttemptAt) ?? Date()
        self.attemptCount = try c.decodeIfPresent(Int.self, forKey: .attemptCount) ?? 1
    }
}

/// Pure, unit-testable progress update calculator that fixes all v1 bugs:
/// 1. Prevents infinite star farming on replay (only adds delta above previous best).
/// 2. Preserves highest star rating per lesson (never downgrades a 3-star lesson on replay).
/// 3. Increments streak at most once per calendar day (resets if a day is missed).
nonisolated struct ProgressUpdateOutcome: Equatable, Sendable {
    let updatedProgress: UserProgress
    let lessonProgress: LessonProgress
    let starsDelta: Int
    let streakIncremented: Bool
    let newWordsAdded: [String]
}

nonisolated enum ProgressCalculator {
    static func starsForAccuracy(correctCount: Int, totalCount: Int) -> Int {
        guard totalCount > 0, correctCount > 0 else { return 0 }
        let ratio = Double(correctCount) / Double(totalCount)
        if ratio >= 0.90 { return 3 }
        if ratio >= 0.65 { return 2 }
        return 1
    }

    static func applyLessonCompletion(
        current: UserProgress,
        lessonId: String,
        earnedStars: Int,
        learnedWords: [String],
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> ProgressUpdateOutcome {
        let clampedStars = max(0, min(3, earnedStars))
        var next = current

        let existing = current.lessonProgress[lessonId]
        let previousBest = existing?.stars ?? 0
        let bestStars = max(previousBest, clampedStars)
        let starsDelta = max(0, bestStars - previousBest)

        let updatedLesson = LessonProgress(
            stars: bestStars,
            completedAt: existing?.completedAt ?? now,
            lastAttemptAt: now,
            attemptCount: (existing?.attemptCount ?? 0) + 1
        )

        next.lessonProgress[lessonId] = updatedLesson
        next.totalStars = max(0, current.totalStars + starsDelta)

        // Calendar-day streak update
        let streakIncremented: Bool
        if let lastDate = current.lastActivityDate {
            if calendar.isDate(lastDate, inSameDayAs: now) {
                // Already practiced today — keep current streak (min 1 if somehow 0)
                if next.currentStreak == 0 {
                    next.currentStreak = 1
                    streakIncremented = true
                } else {
                    streakIncremented = false
                }
            } else if let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
                      calendar.isDate(lastDate, inSameDayAs: yesterday) {
                next.currentStreak = max(1, current.currentStreak + 1)
                streakIncremented = true
            } else if lastDate < now {
                next.currentStreak = 1
                streakIncremented = true
            } else {
                streakIncremented = false
            }
        } else {
            next.currentStreak = 1
            streakIncremented = true
        }

        next.highestStreak = max(current.highestStreak, next.currentStreak)
        next.lastActivityDate = now

        // Deduplicated learned words
        var existingSet = Set(current.learnedWords.map { $0.lowercased() })
        var added: [String] = []
        for rawWord in learnedWords {
            let trimmed = rawWord.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            let key = trimmed.lowercased()
            if existingSet.insert(key).inserted {
                next.learnedWords.append(trimmed)
                added.append(trimmed)
            }
        }

        return ProgressUpdateOutcome(
            updatedProgress: next,
            lessonProgress: updatedLesson,
            starsDelta: starsDelta,
            streakIncremented: streakIncremented,
            newWordsAdded: added
        )
    }

    /// Merges local guest progress into cloud progress when a user signs in so local work isn't lost.
    static func merge(local: UserProgress, cloud: UserProgress) -> UserProgress {
        var merged = cloud
        var mergedLessons = cloud.lessonProgress
        var totalFromLessonsDelta = 0

        for (lessonId, localLP) in local.lessonProgress {
            if let cloudLP = mergedLessons[lessonId] {
                let best = max(cloudLP.stars, localLP.stars)
                totalFromLessonsDelta += max(0, best - cloudLP.stars)
                mergedLessons[lessonId] = LessonProgress(
                    stars: best,
                    completedAt: min(cloudLP.completedAt, localLP.completedAt),
                    lastAttemptAt: max(cloudLP.lastAttemptAt, localLP.lastAttemptAt),
                    attemptCount: max(cloudLP.attemptCount, localLP.attemptCount)
                )
            } else {
                mergedLessons[lessonId] = localLP
                totalFromLessonsDelta += localLP.stars
            }
        }

        merged.lessonProgress = mergedLessons
        merged.totalStars = max(cloud.totalStars + totalFromLessonsDelta, local.totalStars)
        merged.currentStreak = max(cloud.currentStreak, local.currentStreak)
        merged.highestStreak = max(cloud.highestStreak, local.highestStreak, merged.currentStreak)
        if let localDate = local.lastActivityDate, let cloudDate = cloud.lastActivityDate {
            merged.lastActivityDate = max(localDate, cloudDate)
        } else {
            merged.lastActivityDate = cloud.lastActivityDate ?? local.lastActivityDate
        }

        var wordSet = Set(cloud.learnedWords.map { $0.lowercased() })
        var words = cloud.learnedWords
        for w in local.learnedWords where wordSet.insert(w.lowercased()).inserted {
            words.append(w)
        }
        merged.learnedWords = words

        // Merge evidence events idempotently by event ID.
        var eventMap = Dictionary(cloud.evidenceEvents.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        for event in local.evidenceEvents {
            eventMap[event.id] = eventMap[event.id] ?? event
        }
        merged.evidenceEvents = eventMap.values.sorted { $0.timestamp < $1.timestamp }

        // Merge per-sense mastery records conservatively without downgrading mastery.
        var mergedSenses = cloud.senseProgress
        for (senseId, localRecord) in local.senseProgress {
            if let cloudRecord = mergedSenses[senseId] {
                mergedSenses[senseId] = mergeSenseRecord(local: localRecord, cloud: cloudRecord)
            } else {
                mergedSenses[senseId] = localRecord
            }
        }
        merged.senseProgress = mergedSenses

        // Merge completed units by stable canonical unit key (never relock earned access).
        var mergedUnits = cloud.completedUnits
        for (unitKey, localCompletion) in local.completedUnits {
            if let cloudCompletion = mergedUnits[unitKey] {
                mergedUnits[unitKey] = UnitCompletionRecord(
                    unitKey: unitKey,
                    catalogRevision: max(cloudCompletion.catalogRevision, localCompletion.catalogRevision),
                    completedAt: min(cloudCompletion.completedAt, localCompletion.completedAt),
                    earnedViaLegacy: cloudCompletion.earnedViaLegacy && localCompletion.earnedViaLegacy
                )
            } else {
                mergedUnits[unitKey] = localCompletion
            }
        }
        merged.completedUnits = mergedUnits

        var unresolvedSet = Set(cloud.legacyUnresolvedWords.map { $0.lowercased() })
        var unresolved = cloud.legacyUnresolvedWords
        for w in local.legacyUnresolvedWords where unresolvedSet.insert(w.lowercased()).inserted {
            unresolved.append(w)
        }
        merged.legacyUnresolvedWords = unresolved

        var reportMap = Dictionary(cloud.unrecognizedReplyReports.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        for r in local.unrecognizedReplyReports {
            reportMap[r.id] = reportMap[r.id] ?? r
        }
        merged.unrecognizedReplyReports = reportMap.values.sorted { $0.reportedAt < $1.reportedAt }

        return merged
    }

    // MARK: - Mastery Evidence, Migration & Unit Completion

    /// Applies one idempotent learning evidence event to `UserProgress` and evaluates
    /// whether any course units have newly achieved full core mastery.
    static func recordEvidence(
        _ event: LearningEvidenceEvent,
        current: UserProgress,
        course: LearningCourse? = nil,
        calendar: Calendar = .current
    ) -> UserProgress {
        // Idempotent guard: duplicate event IDs never double-count or trigger side effects.
        guard !current.evidenceEvents.contains(where: { $0.id == event.id }) else {
            return current
        }

        var next = current
        next.evidenceEvents.append(event)
        // Keep bounded event log while retaining all derived mastery state in `senseProgress`.
        if next.evidenceEvents.count > 1000 {
            next.evidenceEvents.removeFirst(next.evidenceEvents.count - 1000)
        }

        var record = next.senseProgress[event.senseId] ?? SenseMasteryRecord(senseId: event.senseId)
        if record.introducedAt == nil {
            record.introducedAt = event.timestamp
        }

        // Ensure introduced sense appears in `learnedWords` for Kamus & legacy compatibility.
        if let sense = VocabularyCatalog.sense(for: event.senseId) {
            let word = sense.dictionaryWord
            if !next.learnedWords.contains(where: { $0.caseInsensitiveCompare(word) == .orderedSame }) {
                next.learnedWords.append(word)
            }
        }

        let wasMastered = record.isMastered

        switch event.skill {
        case .exposure:
            record.exposureCount += 1

        case .supportedAttempt:
            record.supportedAttempts += 1
            if event.firstAttemptCorrect {
                record.supportedSuccesses += 1
            } else {
                record.needsRetry = true
                record.lastMissedAt = event.timestamp
                record.reviewIntervalDays = SpacedReviewSchedule.intervalsDays[0]
                record.nextReviewAt = event.timestamp
            }
            record.lastAttemptAt = event.timestamp

        case .unaidedComprehension:
            record.lastAttemptAt = event.timestamp
            if event.isUnassistedSuccess {
                if !record.unaidedComprehensionContexts.contains(event.contextId) {
                    record.unaidedComprehensionContexts.append(event.contextId)
                }
                record.lastUnaidedSuccessAt = event.timestamp
                record.needsRetry = false
            } else if event.firstAttemptCorrect {
                // Correct only with hint, dictionary lookup, or revealing visual cue -> supported practice.
                record.supportedAttempts += 1
                record.supportedSuccesses += 1
            } else {
                record.needsRetry = true
                record.lastMissedAt = event.timestamp
                record.reviewIntervalDays = SpacedReviewSchedule.intervalsDays[0]
                record.nextReviewAt = event.timestamp
            }

        case .unaidedProduction:
            record.lastAttemptAt = event.timestamp
            if event.isUnassistedSuccess {
                if !record.unaidedProductionContexts.contains(event.contextId) {
                    record.unaidedProductionContexts.append(event.contextId)
                }
                record.lastUnaidedSuccessAt = event.timestamp
                record.needsRetry = false
            } else if event.firstAttemptCorrect {
                // Correct only with hint, dictionary lookup, or revealing visual cue -> supported practice.
                record.supportedAttempts += 1
                record.supportedSuccesses += 1
            } else {
                record.needsRetry = true
                record.lastMissedAt = event.timestamp
                record.reviewIntervalDays = SpacedReviewSchedule.intervalsDays[0]
                record.nextReviewAt = event.timestamp
            }

        case .delayedRecall:
            record.lastAttemptAt = event.timestamp
            if event.isUnassistedSuccess {
                record.lastUnaidedSuccessAt = event.timestamp
                record.needsRetry = false
                let nextInterval = SpacedReviewSchedule.nextIntervalDays(after: record.reviewIntervalDays, succeeded: true)
                record.reviewIntervalDays = nextInterval
                record.nextReviewAt = SpacedReviewSchedule.nextDate(from: event.timestamp, intervalDays: nextInterval, calendar: calendar)
            } else if event.firstAttemptCorrect {
                record.supportedAttempts += 1
                record.supportedSuccesses += 1
                let shortInterval = SpacedReviewSchedule.intervalsDays[0]
                record.reviewIntervalDays = shortInterval
                record.nextReviewAt = SpacedReviewSchedule.nextDate(from: event.timestamp, intervalDays: shortInterval, calendar: calendar)
            } else {
                record.needsRetry = true
                record.lastMissedAt = event.timestamp
                let shortInterval = SpacedReviewSchedule.intervalsDays[0]
                record.reviewIntervalDays = shortInterval
                record.nextReviewAt = event.timestamp
            }
        }

        // Check if fresh-context comprehension + production newly earned Dikuasai.
        if !wasMastered && record.hasFreshContextTransfer {
            record.masteredAt = event.timestamp
            record.needsRetry = false
            let initialInterval = SpacedReviewSchedule.intervalsDays[0]
            record.reviewIntervalDays = max(record.reviewIntervalDays, initialInterval)
            record.nextReviewAt = SpacedReviewSchedule.nextDate(from: event.timestamp, intervalDays: record.reviewIntervalDays, calendar: calendar)
        }

        next.senseProgress[event.senseId] = record

        if let course {
            next = updateCompletedUnits(in: next, course: course, now: event.timestamp)
        }
        return next
    }

    /// Saves unit completion whenever all required senses of a unit are mastered.
    /// Never removes an already-saved completion record.
    static func updateCompletedUnits(
        in progress: UserProgress,
        course: LearningCourse,
        now: Date = Date()
    ) -> UserProgress {
        var next = progress
        for unit in course.units where !unit.requiredSenseIds.isEmpty {
            let allMastered = unit.requiredSenseIds.allSatisfy { next.isSenseMastered($0) }
            if allMastered {
                if let existing = next.completedUnits[unit.canonicalId] {
                    next.completedUnits[unit.canonicalId] = UnitCompletionRecord(
                        unitKey: unit.canonicalId,
                        catalogRevision: max(existing.catalogRevision, unit.catalogRevision),
                        completedAt: existing.completedAt,
                        earnedViaLegacy: false
                    )
                } else {
                    next.completedUnits[unit.canonicalId] = UnitCompletionRecord(
                        unitKey: unit.canonicalId,
                        catalogRevision: unit.catalogRevision,
                        completedAt: now,
                        earnedViaLegacy: false
                    )
                }
            }
        }
        return next
    }

    /// Migrates legacy `learned_words` to introduced `SenseMasteryRecord`s without
    /// ever fabricating comprehension, production, or mastery. Ambiguous or unknown
    /// words are retained in `legacyUnresolvedWords` and `learnedWords`.
    static func migrateLegacyProgress(_ progress: UserProgress, now: Date = Date()) -> UserProgress {
        var next = progress
        var unresolvedSet = Set(next.legacyUnresolvedWords.map { $0.lowercased() })

        for raw in progress.learnedWords {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            if let sense = VocabularyCatalog.sense(matchingLegacyWord: trimmed) {
                if next.senseProgress[sense.id] == nil {
                    next.senseProgress[sense.id] = SenseMasteryRecord(
                        senseId: sense.id,
                        introducedAt: progress.lastActivityDate ?? now,
                        exposureCount: 1
                    )
                }
            } else if unresolvedSet.insert(trimmed.lowercased()).inserted {
                next.legacyUnresolvedWords.append(trimmed)
            }
        }
        return next
    }

    private static func mergeSenseRecord(local: SenseMasteryRecord, cloud: SenseMasteryRecord) -> SenseMasteryRecord {
        func earliest(_ a: Date?, _ b: Date?) -> Date? {
            switch (a, b) {
            case let (x?, y?): min(x, y)
            case let (x?, nil): x
            case let (nil, y?): y
            case (nil, nil): nil
            }
        }
        func latest(_ a: Date?, _ b: Date?) -> Date? {
            switch (a, b) {
            case let (x?, y?): max(x, y)
            case let (x?, nil): x
            case let (nil, y?): y
            case (nil, nil): nil
            }
        }
        func unionOrdered(_ a: [String], _ b: [String]) -> [String] {
            var seen = Set<String>()
            return (a + b).filter { seen.insert($0).inserted }
        }

        let compContexts = unionOrdered(cloud.unaidedComprehensionContexts, local.unaidedComprehensionContexts)
        let prodContexts = unionOrdered(cloud.unaidedProductionContexts, local.unaidedProductionContexts)
        let lastSuccess = latest(cloud.lastUnaidedSuccessAt, local.lastUnaidedSuccessAt)
        let lastMiss = latest(cloud.lastMissedAt, local.lastMissedAt)
        let needsRetry: Bool
        if let lastMiss, let lastSuccess {
            needsRetry = lastMiss > lastSuccess
        } else if lastMiss != nil {
            needsRetry = true
        } else {
            needsRetry = false
        }

        var merged = SenseMasteryRecord(
            senseId: cloud.senseId,
            introducedAt: earliest(cloud.introducedAt, local.introducedAt),
            exposureCount: max(cloud.exposureCount, local.exposureCount),
            supportedAttempts: max(cloud.supportedAttempts, local.supportedAttempts),
            supportedSuccesses: max(cloud.supportedSuccesses, local.supportedSuccesses),
            unaidedComprehensionContexts: compContexts,
            unaidedProductionContexts: prodContexts,
            lastAttemptAt: latest(cloud.lastAttemptAt, local.lastAttemptAt),
            lastUnaidedSuccessAt: lastSuccess,
            lastMissedAt: lastMiss,
            needsRetry: needsRetry,
            nextReviewAt: latest(cloud.nextReviewAt, local.nextReviewAt),
            reviewIntervalDays: max(cloud.reviewIntervalDays, local.reviewIntervalDays),
            masteredAt: earliest(cloud.masteredAt, local.masteredAt)
        )
        if merged.masteredAt == nil && merged.hasFreshContextTransfer {
            merged.masteredAt = lastSuccess ?? latest(cloud.lastAttemptAt, local.lastAttemptAt)
        }
        return merged
    }
}
