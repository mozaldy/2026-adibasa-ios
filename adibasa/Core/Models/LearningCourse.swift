import Foundation

nonisolated enum JourneyLandscape: String, CaseIterable, Hashable, Sendable {
    case village, city, river, mountain, beach

    var title: String {
        switch self {
        case .village: "Desa"
        case .city: "Kota"
        case .river: "Sungai"
        case .mountain: "Gunung"
        case .beach: "Pantai"
        }
    }
}

nonisolated struct JourneyUnit: Identifiable, Hashable, Sendable {
    let id: String
    /// Permanent `sectionId/unitId` key that never shifts when new units or duplicate IDs are added.
    let canonicalId: String
    let title: String
    let landscape: JourneyLandscape
    let lessons: [Lesson]
    let catalogRevision: Int
    let communicativeGoal: String
    let guidePersonaId: String?
    let handoffPersonaId: String?
    let requiredSenseIds: [String]
    let supportingSenseIds: [String]
    let legacyLessonIds: [String]

    init(
        id: String,
        canonicalId: String? = nil,
        title: String,
        landscape: JourneyLandscape,
        lessons: [Lesson],
        catalogRevision: Int = 1,
        communicativeGoal: String = "",
        guidePersonaId: String? = nil,
        handoffPersonaId: String? = nil,
        requiredSenseIds: [String] = [],
        supportingSenseIds: [String] = [],
        legacyLessonIds: [String] = []
    ) {
        self.id = id
        self.canonicalId = canonicalId ?? id
        self.title = title
        self.landscape = landscape
        self.lessons = lessons
        self.catalogRevision = catalogRevision
        self.communicativeGoal = communicativeGoal
        self.guidePersonaId = guidePersonaId
        self.handoffPersonaId = handoffPersonaId
        self.requiredSenseIds = requiredSenseIds
        self.supportingSenseIds = supportingSenseIds
        self.legacyLessonIds = legacyLessonIds
    }

    var hasMasteryCatalog: Bool {
        !requiredSenseIds.isEmpty
    }

    var guideDisplayName: String? {
        guard let guidePersonaId else { return nil }
        return RiveCharacterAsset.from(personaId: guidePersonaId)?.displayName
    }

    var handoffDisplayName: String? {
        guard let handoffPersonaId else { return nil }
        return RiveCharacterAsset.from(personaId: handoffPersonaId)?.displayName
    }
}

/// One shared access & mastery decision used across the map, accessible list,
/// passport, lesson picker, and next-unit navigation.
nonisolated struct UnitAccessDecision: Equatable, Sendable {
    let unitIndex: Int
    let canonicalUnitId: String
    let hasCompatibleCatalog: Bool
    let isUnlocked: Bool
    let isCompleted: Bool
    let isLegacyUnlocked: Bool
    let masteredSenseIds: [String]
    let remainingSenseIds: [String]
    let lockReason: String?

    var totalRequiredCount: Int {
        masteredSenseIds.count + remainingSenseIds.count
    }

    var masteredCount: Int {
        masteredSenseIds.count
    }
}

/// Structured learner snapshot passed to guided Ngobrol and free chat.
/// Strictly excludes unseen vocabulary from later lessons/units.
nonisolated struct LearnerChatContext: Equatable, Sendable {
    let unitCanonicalId: String
    let unitTitle: String
    let catalogRevision: Int
    let partnerPersonaId: String
    let communicativeGoal: String
    let knownSenseIds: [String]
    let masteredSenseIds: [String]
    let weakSenseIds: [String]
    let targetSenseId: String?
}

nonisolated struct LearningCourse: Sendable {
    let title: String
    let units: [JourneyUnit]
    let isOffline: Bool

    static let starter: LearningCourse = {
        let entries = OfflineStarterCurriculum.sections.flatMap { section in
            OfflineStarterCurriculum.units(for: section.id).map { unit in
                (section, unit, OfflineStarterCurriculum.lessons(for: unit.id))
            }
        }
        return assemble(entries, isOffline: true).includingCafe()
    }()

    typealias Entry = (section: LearningSection, unit: LearningUnit, lessons: [Lesson])

    static func assemble(_ entries: [Entry], isOffline: Bool) -> LearningCourse {
        let ordered = entries.sorted {
            ($0.section.order, $0.section.id, $0.unit.order, $0.unit.id) <
            ($1.section.order, $1.section.id, $1.unit.order, $1.unit.id)
        }
        let counts = Dictionary(grouping: ordered, by: { $0.unit.id }).mapValues(\.count)
        let landscapes = JourneyLandscape.allCases
        let units = ordered.enumerated().map { index, entry in
            let unit = entry.unit
            // Unit document IDs are only unique within a section. Lesson IDs are
            // existing progress keys and must pass through unchanged.
            let id = counts[unit.id] == 1 ? unit.id : "\(entry.section.id)/\(unit.id)"
            let canonicalId = "\(entry.section.id)/\(unit.id)"
            return JourneyUnit(
                id: id,
                canonicalId: canonicalId,
                title: unit.title,
                landscape: unit.landscape ?? landscapes[index % landscapes.count],
                lessons: entry.lessons.sorted { ($0.order, $0.id) < ($1.order, $1.id) },
                catalogRevision: unit.catalogRevision,
                communicativeGoal: unit.communicativeGoal,
                guidePersonaId: unit.guidePersonaId,
                handoffPersonaId: unit.handoffPersonaId,
                requiredSenseIds: unit.requiredSenseIds,
                supportingSenseIds: unit.supportingSenseIds,
                legacyLessonIds: unit.legacyLessonIds
            )
        }
        return LearningCourse(title: "Basa Jawa Arekan", units: units, isOffline: isOffline)
    }
}

extension JourneyUnit {
    func finishedCount(_ progress: UserProgress) -> Int {
        lessons.count { progress.lessonProgress[$0.id] != nil }
    }

    func masteredSenseIds(_ progress: UserProgress) -> [String] {
        requiredSenseIds.filter { progress.isSenseMastered($0) }
    }

    func remainingSenseIds(_ progress: UserProgress) -> [String] {
        requiredSenseIds.filter { !progress.isSenseMastered($0) }
    }

    func isAllLessonsFinished(_ progress: UserProgress) -> Bool {
        // Completing the published route before the café was added earned
        // a passport stamp. Keep that stamp without manufacturing a result,
        // only when a later original lesson in the unit is already complete.
        !lessons.isEmpty && lessons.indices.allSatisfy { index in
            progress.lessonProgress[lessons[index].id] != nil ||
                isLegacyBypassedCafe(at: index, progress: progress)
        }
    }

    /// True if a returning learner completed all legacy lessons of this unit before
    /// the mastery catalog existed (preserving prior access without fabricating mastery).
    func hasLegacyCompletion(_ progress: UserProgress) -> Bool {
        guard !legacyLessonIds.isEmpty, progress.evidenceEvents.isEmpty else { return false }
        return legacyLessonIds.allSatisfy { progress.lessonProgress[$0] != nil }
    }

    func isFinished(_ progress: UserProgress) -> Bool {
        if hasMasteryCatalog {
            if progress.completedUnits[canonicalId] != nil {
                return true
            }
            if remainingSenseIds(progress).isEmpty {
                return true
            }
            if hasLegacyCompletion(progress) {
                return true
            }
            return false
        }
        return isAllLessonsFinished(progress)
    }

    func nextLesson(_ progress: UserProgress) -> Int {
        lessons.indices.first { index in
            progress.lessonProgress[lessons[index].id] == nil &&
                !isLegacyBypassedCafe(at: index, progress: progress)
        } ?? lessons.firstIndex { progress.lessonProgress[$0.id] == nil } ?? 0
    }

    func isLessonLocked(at index: Int, progress: UserProgress) -> Bool {
        guard lessons.indices.contains(index), index > 0 else { return false }
        guard progress.lessonProgress[lessons[index].id] == nil else { return false }
        var previous = index - 1
        while previous >= 0 && isLegacyBypassedCafe(at: previous, progress: progress) {
            previous -= 1
        }
        guard previous >= 0 else { return false }
        return progress.lessonProgress[lessons[previous].id] == nil
    }

    private func isLegacyBypassedCafe(at index: Int, progress: UserProgress) -> Bool {
        guard lessons.indices.contains(index), lessons[index].id == CafeLesson.id else {
            return false
        }
        return lessons.dropFirst(index + 1).contains {
            $0.id != CafeLesson.id && progress.lessonProgress[$0.id] != nil
        }
    }
}

extension LearningCourse {
    /// Furthest unit index where the learner already has saved lesson progress
    /// or a saved unit completion record. Returning learners never lose access to
    /// units up to this frontier.
    func highestReachedUnitIndex(_ progress: UserProgress) -> Int {
        var furthest = 0
        for (index, unit) in units.enumerated() {
            let hasLesson = unit.lessons.contains {
                $0.id != CafeLesson.id && progress.lessonProgress[$0.id] != nil
            }
            let hasCompletion = progress.completedUnits[unit.canonicalId] != nil
            if hasLesson || hasCompletion {
                furthest = max(furthest, index)
            }
        }
        return furthest
    }

    /// Single source of truth for unit access, lock reasons, and mastery progress.
    func accessDecision(forUnitAt index: Int, progress: UserProgress) -> UnitAccessDecision {
        guard units.indices.contains(index) else {
            return UnitAccessDecision(
                unitIndex: index,
                canonicalUnitId: "",
                hasCompatibleCatalog: false,
                isUnlocked: false,
                isCompleted: false,
                isLegacyUnlocked: false,
                masteredSenseIds: [],
                remainingSenseIds: [],
                lockReason: nil
            )
        }

        let unit = units[index]
        let hasCatalog = unit.hasMasteryCatalog
        let mastered = unit.masteredSenseIds(progress)
        let remaining = unit.remainingSenseIds(progress)
        let completed = isUnitFinished(at: index, progress: progress)
        let furthest = highestReachedUnitIndex(progress)

        if index == 0 {
            return UnitAccessDecision(
                unitIndex: index,
                canonicalUnitId: unit.canonicalId,
                hasCompatibleCatalog: hasCatalog,
                isUnlocked: true,
                isCompleted: completed,
                isLegacyUnlocked: false,
                masteredSenseIds: mastered,
                remainingSenseIds: remaining,
                lockReason: nil
            )
        }

        // Preserve access for returning learners who already reached this unit or beyond.
        let legacyReached = index <= furthest
        let prevIndex = index - 1
        let prevUnit = units[prevIndex]
        let prevCompleted = isUnitFinished(at: prevIndex, progress: progress)

        // Legacy remote courses without a compatible catalog preserve open navigation.
        if !prevUnit.hasMasteryCatalog {
            return UnitAccessDecision(
                unitIndex: index,
                canonicalUnitId: unit.canonicalId,
                hasCompatibleCatalog: hasCatalog,
                isUnlocked: true,
                isCompleted: completed,
                isLegacyUnlocked: false,
                masteredSenseIds: mastered,
                remainingSenseIds: remaining,
                lockReason: nil
            )
        }

        let unlocked = prevCompleted || legacyReached
        let lockReason: String?
        if unlocked {
            lockReason = nil
        } else {
            let prevRemaining = prevUnit.remainingSenseIds(progress)
            let count = prevRemaining.count
            if count == 1, let onlyId = prevRemaining.first, let sense = VocabularyCatalog.sense(for: onlyId) {
                lockReason = "Kuasai “\(sense.form)” di \(prevUnit.title) untuk membuka unit ini."
            } else {
                lockReason = "Kuasai \(count) kata lagi di \(prevUnit.title) untuk membuka unit ini."
            }
        }

        return UnitAccessDecision(
            unitIndex: index,
            canonicalUnitId: unit.canonicalId,
            hasCompatibleCatalog: hasCatalog,
            isUnlocked: unlocked,
            isCompleted: completed,
            isLegacyUnlocked: !prevCompleted && legacyReached,
            masteredSenseIds: mastered,
            remainingSenseIds: remaining,
            lockReason: lockReason
        )
    }

    func currentUnit(_ progress: UserProgress) -> Int {
        units.indices.first { index in
            !isUnitFinished(at: index, progress: progress)
        } ?? max(0, units.count - 1)
    }

    func isUnitFinished(at index: Int, progress: UserProgress) -> Bool {
        guard units.indices.contains(index) else { return false }
        let unit = units[index]
        if unit.isFinished(progress) { return true }

        // Returning learner who already progressed into a later unit keeps earlier units finished
        // without manufacturing synthetic lesson or mastery records.
        let hasLaterUnitProgress = units.dropFirst(index + 1).contains { laterUnit in
            laterUnit.lessons.contains {
                $0.id != CafeLesson.id && progress.lessonProgress[$0.id] != nil
            } || progress.completedUnits[laterUnit.canonicalId] != nil
        }

        if unit.hasMasteryCatalog {
            // Only count legacy-complete if they completed original lessons OR progressed beyond.
            if hasLaterUnitProgress && unit.lessons.contains(where: { $0.id != CafeLesson.id && progress.lessonProgress[$0.id] != nil }) {
                return true
            }
            return false
        }

        guard unit.lessons.contains(where: { $0.id != CafeLesson.id }),
              unit.lessons.allSatisfy({
                  progress.lessonProgress[$0.id] != nil || $0.id == CafeLesson.id
              }) else {
            return false
        }
        return hasLaterUnitProgress
    }

    // MARK: - Focused Retry & Spaced Review Builders

    /// Builds a targeted, offline retry session covering ONLY the missing checks
    /// (comprehension and/or production in fresh contexts) for remaining items in a unit.
    func focusedRetryLesson(for unit: JourneyUnit, progress: UserProgress, limit: Int = 5) -> Lesson? {
        let remaining = unit.remainingSenseIds(progress)
        guard !remaining.isEmpty else { return nil }

        let chosen = Array(remaining.prefix(limit))
        var challenges: [Challenge] = []
        var order = 1

        // 1. Add missing comprehension checks first (fresh context, no revealing cues).
        for senseId in chosen {
            let record = progress.masteryRecord(for: senseId)
            guard !record.hasUnaidedComprehension,
                  let sense = VocabularyCatalog.sense(for: senseId),
                  let card = sense.practiceCard else { continue }
            challenges.append(Challenge(
                id: "retry_\(unit.id)_comp_\(senseId)_\(order)",
                order: order,
                question: card.comprehensionQuestion,
                instruction: "Latihan fokus · Pahami maksudnya",
                type: .multipleChoice,
                wordToLearn: sense.dictionaryWord,
                payload: .multipleChoice(options: card.comprehensionOptions.map {
                    ChallengeOption(text: $0.text, correct: $0.correct)
                }),
                assessedSenseIds: [senseId],
                skill: .unaidedComprehension,
                contextId: card.comprehensionContextId,
                speakerPersonaId: unit.guidePersonaId ?? card.partnerPersonaId,
                dialogueLine: card.comprehensionLine,
                dialogueTranslation: nil,
                hasRevealingVisualCue: false,
                hint: card.hint
            ))
            order += 1
        }

        // 2. Add missing production checks in a distinct fresh context (different speaker/setting).
        for senseId in chosen {
            let record = progress.masteryRecord(for: senseId)
            let needsProd = !record.hasUnaidedProduction || !record.hasFreshContextTransfer
            guard needsProd,
                  let sense = VocabularyCatalog.sense(for: senseId),
                  let card = sense.practiceCard else { continue }
            let partner = unit.handoffPersonaId ?? card.partnerPersonaId
            challenges.append(Challenge(
                id: "retry_\(unit.id)_prod_\(senseId)_\(order)",
                order: order,
                question: card.goalIndonesian,
                instruction: "Latihan fokus · Pakai sendiri",
                type: .freeReply,
                wordToLearn: sense.dictionaryWord,
                payload: .freeReply(ReplyPrompt(
                    senseId: senseId,
                    speakerPersonaId: partner,
                    settingLabel: card.settingLabel,
                    partnerLine: card.partnerLine,
                    partnerTranslation: nil,
                    hint: card.hint,
                    exampleReply: card.exampleReply,
                    acceptedReplies: card.acceptedReplies,
                    fallbackExplanation: card.fallbackExplanation,
                    accessibleChoices: card.accessibleReplyChoices
                )),
                assessedSenseIds: [senseId],
                skill: .unaidedProduction,
                contextId: card.contextId,
                speakerPersonaId: partner,
                dialogueLine: card.partnerLine,
                dialogueTranslation: nil,
                hasRevealingVisualCue: false,
                hint: card.hint
            ))
            order += 1
        }

        guard !challenges.isEmpty else { return nil }
        let label = chosen.count == 1 ? "Latih 1 kata lagi" : "Latih \(chosen.count) kata lagi"
        return Lesson(
            id: "focused_retry_\(unit.id)",
            order: 99,
            title: label,
            newChallengeCount: challenges.count,
            srsChallengeCount: challenges.count,
            challenges: challenges,
            communicativeGoal: "Lengkapi pemahaman dan pemakaian mandiri agar siap lanjut ke unit berikutnya.",
            speakerPersonaId: unit.handoffPersonaId ?? unit.guidePersonaId,
            isHandoffStop: true
        )
    }

    /// Builds a short spaced-review session for due senses without ever relocking units.
    func spacedReviewLesson(for progress: UserProgress, now: Date = Date(), limit: Int = 4) -> Lesson? {
        let dueIds = progress.dueReviewSenseIds(at: now).prefix(limit)
        guard !dueIds.isEmpty else { return nil }

        var challenges: [Challenge] = []
        var order = 1
        for senseId in dueIds {
            guard let sense = VocabularyCatalog.sense(for: senseId),
                  let card = sense.practiceCard else { continue }
            let record = progress.masteryRecord(for: senseId)
            if !record.hasUnaidedComprehension {
                challenges.append(Challenge(
                    id: "review_comp_\(senseId)_\(order)",
                    order: order,
                    question: card.comprehensionQuestion,
                    instruction: "Ulasan singkat · Pahami arti",
                    type: .multipleChoice,
                    wordToLearn: sense.dictionaryWord,
                    payload: .multipleChoice(options: card.comprehensionOptions.map {
                        ChallengeOption(text: $0.text, correct: $0.correct)
                    }),
                    assessedSenseIds: [senseId],
                    skill: record.isMastered ? .delayedRecall : .unaidedComprehension,
                    contextId: card.comprehensionContextId,
                    speakerPersonaId: card.partnerPersonaId,
                    dialogueLine: card.comprehensionLine,
                    dialogueTranslation: nil,
                    hasRevealingVisualCue: false,
                    hint: card.hint
                ))
            } else {
                challenges.append(Challenge(
                    id: "review_prod_\(senseId)_\(order)",
                    order: order,
                    question: card.goalIndonesian,
                    instruction: "Ulasan singkat · Ingat kembali",
                    type: .freeReply,
                    wordToLearn: sense.dictionaryWord,
                    payload: .freeReply(ReplyPrompt(
                        senseId: senseId,
                        speakerPersonaId: card.partnerPersonaId,
                        settingLabel: card.settingLabel,
                        partnerLine: card.partnerLine,
                        partnerTranslation: nil,
                        hint: card.hint,
                        exampleReply: card.exampleReply,
                        acceptedReplies: card.acceptedReplies,
                        fallbackExplanation: card.fallbackExplanation,
                        accessibleChoices: card.accessibleReplyChoices
                    )),
                    assessedSenseIds: [senseId],
                    skill: record.isMastered ? .delayedRecall : .unaidedProduction,
                    contextId: card.contextId,
                    speakerPersonaId: card.partnerPersonaId,
                    dialogueLine: card.partnerLine,
                    dialogueTranslation: nil,
                    hasRevealingVisualCue: false,
                    hint: card.hint
                ))
            }
            order += 1
        }
        guard !challenges.isEmpty else { return nil }
        return Lesson(
            id: "spaced_review_session",
            order: 100,
            title: "Ulasan kosakata",
            newChallengeCount: 0,
            srsChallengeCount: challenges.count,
            challenges: challenges,
            communicativeGoal: "Mengingat kembali kosakata yang perlu diulang tanpa mengunci progresmu.",
            speakerPersonaId: "char_wulan"
        )
    }

    /// Resolves the learner's current unit, partner, known vocabulary so far, mastered
    /// vocabulary, and weak targets for Ngobrol — excluding unseen material in later lessons/units.
    func learnerChatContext(
        for progress: UserProgress,
        preferredUnitIndex: Int? = nil,
        targetSenseId: String? = nil
    ) -> LearnerChatContext {
        let unitIndex = preferredUnitIndex.flatMap { units.indices.contains($0) ? $0 : nil } ?? currentUnit(progress)
        let unit = units.indices.contains(unitIndex) ? units[unitIndex] : nil

        // Known senses = senses introduced in senseProgress OR from already completed lessons
        // up through the current unit (never leaking unseen later lessons or units!).
        var knownSet = Set<String>()
        var knownOrdered: [String] = []

        func addKnown(_ sid: String) {
            if knownSet.insert(sid).inserted {
                knownOrdered.append(sid)
            }
        }

        for (sid, rec) in progress.senseProgress where rec.isIntroduced {
            addKnown(sid)
        }
        for uIdx in 0...min(unitIndex, max(0, units.count - 1)) where units.indices.contains(uIdx) {
            for lesson in units[uIdx].lessons where progress.lessonProgress[lesson.id] != nil {
                for sid in lesson.taughtSenseIds {
                    addKnown(sid)
                }
            }
        }
        if let targetSenseId, VocabularyCatalog.sense(for: targetSenseId) != nil {
            addKnown(targetSenseId)
        }

        let mastered = knownOrdered.filter { progress.isSenseMastered($0) }
        let weak: [String]
        if let unit, unit.hasMasteryCatalog {
            let unitWeak = unit.requiredSenseIds.filter { sid in
                knownSet.contains(sid) && (!progress.isSenseMastered(sid) || progress.masteryRecord(for: sid).needsRetry)
            }
            let dueElsewhere = progress.dueReviewSenseIds().filter { !unitWeak.contains($0) }
            weak = Array((unitWeak + dueElsewhere).prefix(5))
        } else {
            weak = Array(progress.dueReviewSenseIds().prefix(5))
        }

        let partner = targetSenseId
            .flatMap { VocabularyCatalog.sense(for: $0)?.practiceCard?.partnerPersonaId }
            ?? unit?.guidePersonaId
            ?? "char_wulan"

        return LearnerChatContext(
            unitCanonicalId: unit?.canonicalId ?? "offline_sec_1/offline_unit_1_1",
            unitTitle: unit?.title ?? "Ketemu Kanca",
            catalogRevision: unit?.catalogRevision ?? 1,
            partnerPersonaId: partner,
            communicativeGoal: unit?.communicativeGoal ?? "Menyapa teman dan berlatih percakapan Ngoko Arekan sehari-hari.",
            knownSenseIds: knownOrdered,
            masteredSenseIds: mastered,
            weakSenseIds: weak,
            targetSenseId: targetSenseId
        )
    }

    /// Finds the unit containing a given sense ID in its core catalog.
    func unit(containingSenseId senseId: String) -> JourneyUnit? {
        units.first { $0.requiredSenseIds.contains(senseId) }
    }
}
