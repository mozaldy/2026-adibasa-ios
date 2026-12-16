import Foundation

/// Distinct evidence dimensions tracked separately per vocabulary sense.
/// Exposure and supported practice never substitute for unaided comprehension or production.
nonisolated enum LearningEvidenceSkill: String, Codable, Hashable, Sendable {
    case exposure
    case supportedAttempt = "supported_attempt"
    case unaidedComprehension = "unaided_comprehension"
    case unaidedProduction = "unaided_production"
    case delayedRecall = "delayed_recall"
}

nonisolated enum LearningEvidenceSource: String, Codable, Hashable, Sendable {
    case belajar
    case guidedNgobrol = "guided_ngobrol"
    case focusedRetry = "focused_retry"
    case spacedReview = "spaced_review"
}

/// Idempotent learning evidence event stored per sense and synced across devices.
/// Raw free-chat messages are never recorded here.
nonisolated struct LearningEvidenceEvent: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let senseId: String
    let activityId: String
    let contextId: String
    let skill: LearningEvidenceSkill
    let firstAttemptCorrect: Bool
    let hintUsed: Bool
    let lookupUsed: Bool
    let visualCueRevealed: Bool
    let retryCount: Int
    let timestamp: Date
    let contentRevision: Int
    let source: LearningEvidenceSource

    enum CodingKeys: String, CodingKey {
        case id
        case senseId = "sense_id"
        case activityId = "activity_id"
        case contextId = "context_id"
        case skill
        case firstAttemptCorrect = "first_attempt_correct"
        case hintUsed = "hint_used"
        case lookupUsed = "lookup_used"
        case visualCueRevealed = "visual_cue_revealed"
        case retryCount = "retry_count"
        case timestamp
        case contentRevision = "content_revision"
        case source
    }

    init(
        id: String = UUID().uuidString,
        senseId: String,
        activityId: String,
        contextId: String,
        skill: LearningEvidenceSkill,
        firstAttemptCorrect: Bool,
        hintUsed: Bool = false,
        lookupUsed: Bool = false,
        visualCueRevealed: Bool = false,
        retryCount: Int = 0,
        timestamp: Date = Date(),
        contentRevision: Int = VocabularyCatalog.catalogRevision,
        source: LearningEvidenceSource = .belajar
    ) {
        self.id = id
        self.senseId = senseId
        self.activityId = activityId
        self.contextId = contextId
        self.skill = skill
        self.firstAttemptCorrect = firstAttemptCorrect
        self.hintUsed = hintUsed
        self.lookupUsed = lookupUsed
        self.visualCueRevealed = visualCueRevealed
        self.retryCount = retryCount
        self.timestamp = timestamp
        self.contentRevision = contentRevision
        self.source = source
    }

    /// True only when the learner responded accurately on the first attempt without
    /// hints, dictionary lookup, or a revealing visual cue.
    var isUnassistedSuccess: Bool {
        firstAttemptCorrect && !hintUsed && !lookupUsed && !visualCueRevealed
    }
}

nonisolated enum SenseMasteryStatus: String, Codable, Hashable, Sendable {
    case notStarted = "not_started"
    case introduced
    case practicing
    case needsRetry = "needs_retry"
    case needsProduction = "needs_production"
    case needsComprehension = "needs_comprehension"
    case mastered

    var badgeText: String {
        switch self {
        case .notStarted: "Belum dipelajari"
        case .introduced: "Baru dikenalkan"
        case .practicing: "Sedang dilatih"
        case .needsRetry: "Perlu diulang"
        case .needsProduction: "Coba pakai sendiri"
        case .needsComprehension: "Cek pemahaman"
        case .mastered: "Dikuasai"
        }
    }
}

/// Per-sense mastery state derived from separate exposure, supported attempt,
/// unaided comprehension, unaided production, and spaced review records.
nonisolated struct SenseMasteryRecord: Codable, Hashable, Sendable {
    let senseId: String
    var introducedAt: Date?
    var exposureCount: Int = 0
    var supportedAttempts: Int = 0
    var supportedSuccesses: Int = 0
    var unaidedComprehensionContexts: [String] = []
    var unaidedProductionContexts: [String] = []
    var lastAttemptAt: Date?
    var lastUnaidedSuccessAt: Date?
    var lastMissedAt: Date?
    var needsRetry: Bool = false
    var nextReviewAt: Date?
    var reviewIntervalDays: Int = 0
    var masteredAt: Date?

    enum CodingKeys: String, CodingKey {
        case senseId = "sense_id"
        case introducedAt = "introduced_at"
        case exposureCount = "exposure_count"
        case supportedAttempts = "supported_attempts"
        case supportedSuccesses = "supported_successes"
        case unaidedComprehensionContexts = "unaided_comprehension_contexts"
        case unaidedProductionContexts = "unaided_production_contexts"
        case lastAttemptAt = "last_attempt_at"
        case lastUnaidedSuccessAt = "last_unaided_success_at"
        case lastMissedAt = "last_missed_at"
        case needsRetry = "needs_retry"
        case nextReviewAt = "next_review_at"
        case reviewIntervalDays = "review_interval_days"
        case masteredAt = "mastered_at"
    }

    init(
        senseId: String,
        introducedAt: Date? = nil,
        exposureCount: Int = 0,
        supportedAttempts: Int = 0,
        supportedSuccesses: Int = 0,
        unaidedComprehensionContexts: [String] = [],
        unaidedProductionContexts: [String] = [],
        lastAttemptAt: Date? = nil,
        lastUnaidedSuccessAt: Date? = nil,
        lastMissedAt: Date? = nil,
        needsRetry: Bool = false,
        nextReviewAt: Date? = nil,
        reviewIntervalDays: Int = 0,
        masteredAt: Date? = nil
    ) {
        self.senseId = senseId
        self.introducedAt = introducedAt
        self.exposureCount = exposureCount
        self.supportedAttempts = supportedAttempts
        self.supportedSuccesses = supportedSuccesses
        self.unaidedComprehensionContexts = unaidedComprehensionContexts
        self.unaidedProductionContexts = unaidedProductionContexts
        self.lastAttemptAt = lastAttemptAt
        self.lastUnaidedSuccessAt = lastUnaidedSuccessAt
        self.lastMissedAt = lastMissedAt
        self.needsRetry = needsRetry
        self.nextReviewAt = nextReviewAt
        self.reviewIntervalDays = reviewIntervalDays
        self.masteredAt = masteredAt
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.senseId = try c.decode(String.self, forKey: .senseId)
        self.introducedAt = try c.decodeIfPresent(Date.self, forKey: .introducedAt)
        self.exposureCount = try c.decodeIfPresent(Int.self, forKey: .exposureCount) ?? 0
        self.supportedAttempts = try c.decodeIfPresent(Int.self, forKey: .supportedAttempts) ?? 0
        self.supportedSuccesses = try c.decodeIfPresent(Int.self, forKey: .supportedSuccesses) ?? 0
        self.unaidedComprehensionContexts = try c.decodeIfPresent([String].self, forKey: .unaidedComprehensionContexts) ?? []
        self.unaidedProductionContexts = try c.decodeIfPresent([String].self, forKey: .unaidedProductionContexts) ?? []
        self.lastAttemptAt = try c.decodeIfPresent(Date.self, forKey: .lastAttemptAt)
        self.lastUnaidedSuccessAt = try c.decodeIfPresent(Date.self, forKey: .lastUnaidedSuccessAt)
        self.lastMissedAt = try c.decodeIfPresent(Date.self, forKey: .lastMissedAt)
        self.needsRetry = try c.decodeIfPresent(Bool.self, forKey: .needsRetry) ?? false
        self.nextReviewAt = try c.decodeIfPresent(Date.self, forKey: .nextReviewAt)
        self.reviewIntervalDays = try c.decodeIfPresent(Int.self, forKey: .reviewIntervalDays) ?? 0
        self.masteredAt = try c.decodeIfPresent(Date.self, forKey: .masteredAt)
    }

    var isIntroduced: Bool {
        introducedAt != nil || exposureCount > 0 || supportedAttempts > 0
            || !unaidedComprehensionContexts.isEmpty || !unaidedProductionContexts.isEmpty
    }

    var hasUnaidedComprehension: Bool {
        !unaidedComprehensionContexts.isEmpty
    }

    var hasUnaidedProduction: Bool {
        !unaidedProductionContexts.isEmpty
    }

    /// True only when the learner has passed BOTH unaided comprehension AND unaided
    /// production in different contexts (fresh-context transfer).
    var hasFreshContextTransfer: Bool {
        for comp in unaidedComprehensionContexts {
            if unaidedProductionContexts.contains(where: { $0 != comp }) {
                return true
            }
        }
        return false
    }

    /// Once earned, Dikuasai is preserved; a later miss schedules focused review
    /// without revoking already-earned unit access.
    var isMastered: Bool {
        masteredAt != nil || hasFreshContextTransfer
    }

    var status: SenseMasteryStatus {
        if isMastered {
            return needsRetry ? .needsRetry : .mastered
        }
        if needsRetry { return .needsRetry }
        if hasUnaidedComprehension && !hasUnaidedProduction { return .needsProduction }
        if hasUnaidedProduction && !hasUnaidedComprehension { return .needsComprehension }
        if hasUnaidedComprehension && hasUnaidedProduction && !hasFreshContextTransfer {
            return .needsProduction
        }
        if supportedAttempts > 0 { return .practicing }
        if isIntroduced { return .introduced }
        return .notStarted
    }

    func isDueForReview(at now: Date = Date()) -> Bool {
        if needsRetry { return true }
        guard let nextReviewAt else { return false }
        return nextReviewAt <= now
    }
}

/// Permanent record of unit completion bound to the catalog revision that was earned.
/// Ensures future content additions or later review misses never relock earned units.
nonisolated struct UnitCompletionRecord: Codable, Hashable, Sendable {
    let unitKey: String
    var catalogRevision: Int
    var completedAt: Date
    var earnedViaLegacy: Bool

    enum CodingKeys: String, CodingKey {
        case unitKey = "unit_key"
        case catalogRevision = "catalog_revision"
        case completedAt = "completed_at"
        case earnedViaLegacy = "earned_via_legacy"
    }

    init(unitKey: String, catalogRevision: Int, completedAt: Date, earnedViaLegacy: Bool = false) {
        self.unitKey = unitKey
        self.catalogRevision = catalogRevision
        self.completedAt = completedAt
        self.earnedViaLegacy = earnedViaLegacy
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.unitKey = try c.decode(String.self, forKey: .unitKey)
        self.catalogRevision = try c.decodeIfPresent(Int.self, forKey: .catalogRevision) ?? 1
        self.completedAt = try c.decodeIfPresent(Date.self, forKey: .completedAt) ?? Date()
        self.earnedViaLegacy = try c.decodeIfPresent(Bool.self, forKey: .earnedViaLegacy) ?? false
    }
}

/// Local learner feedback when an open reply is valid but not yet in the reviewed variant list.
nonisolated struct UnrecognizedReplyReport: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let senseId: String
    let activityId: String
    let replyText: String
    let reportedAt: Date

    init(id: String = UUID().uuidString, senseId: String, activityId: String, replyText: String, reportedAt: Date = Date()) {
        self.id = id
        self.senseId = senseId
        self.activityId = activityId
        self.replyText = replyText
        self.reportedAt = reportedAt
    }
}

/// Pilot spaced-review schedule (1 -> 3 -> 7 -> 14 days).
nonisolated enum SpacedReviewSchedule {
    static let intervalsDays = [1, 3, 7, 14]

    static func nextIntervalDays(after current: Int, succeeded: Bool) -> Int {
        guard succeeded else { return intervalsDays[0] }
        if let next = intervalsDays.first(where: { $0 > current }) {
            return next
        }
        return intervalsDays.last ?? 14
    }

    static func nextDate(from date: Date, intervalDays: Int, calendar: Calendar = .current) -> Date {
        calendar.date(byAdding: .day, value: max(1, intervalDays), to: date)
            ?? date.addingTimeInterval(TimeInterval(max(1, intervalDays) * 86_400))
    }
}
