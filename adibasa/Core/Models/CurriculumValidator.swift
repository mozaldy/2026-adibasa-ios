import Foundation

nonisolated struct CurriculumValidationIssue: Equatable, Hashable, Sendable {
    enum Severity: String, Sendable {
        case error
        case warning
    }

    let severity: Severity
    let code: String
    let message: String
}

nonisolated struct CurriculumValidationReport: Equatable, Sendable {
    let issues: [CurriculumValidationIssue]
    let reviewFlaggedSenseIds: [String]

    var errors: [CurriculumValidationIssue] {
        issues.filter { $0.severity == .error }
    }

    var warnings: [CurriculumValidationIssue] {
        issues.filter { $0.severity == .warning }
    }

    var isValid: Bool {
        errors.isEmpty
    }
}

/// Validates a `LearningCourse` against `VocabularyCatalog` and `DictionaryStore`
/// before accepting catalog-gated mastery progression or publishing a release.
nonisolated enum CurriculumValidator {
    static func validate(
        course: LearningCourse,
        dictionaryEntries: [DictionaryEntry]
    ) -> CurriculumValidationReport {
        var issues: [CurriculumValidationIssue] = []
        var reviewFlagged: [String] = []
        var seenReview = Set<String>()

        let dictByWord = Dictionary(grouping: dictionaryEntries, by: { $0.word.lowercased() })
        let dictBySenseId = Dictionary(
            dictionaryEntries.compactMap { entry -> (String, DictionaryEntry)? in
                guard let sid = entry.senseId, !sid.isEmpty else { return nil }
                return (sid, entry)
            },
            uniquingKeysWith: { first, _ in first }
        )

        var seenCanonicalUnitIds = Set<String>()
        var seenLessonIds = Set<String>()
        var seenChallengeIds = Set<String>()

        for unit in course.units {
            if !seenCanonicalUnitIds.insert(unit.canonicalId).inserted {
                issues.append(.init(
                    severity: .error,
                    code: "duplicate_unit_key",
                    message: "Duplicate canonical unit key: \(unit.canonicalId)"
                ))
            }
            if unit.lessons.isEmpty {
                issues.append(.init(
                    severity: .error,
                    code: "empty_unit",
                    message: "Unit \(unit.canonicalId) has no lessons."
                ))
            }

            if unit.hasMasteryCatalog {
                if unit.communicativeGoal.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    issues.append(.init(
                        severity: .error,
                        code: "missing_unit_goal",
                        message: "Unit \(unit.canonicalId) has no communicative goal."
                    ))
                }
                if unit.guidePersonaId == nil {
                    issues.append(.init(
                        severity: .error,
                        code: "missing_guide_persona",
                        message: "Unit \(unit.canonicalId) has no guide persona ID."
                    ))
                }

                // Collect comprehension & production contexts per sense across all unit lessons.
                var compContextsBySense: [String: Set<String>] = [:]
                var prodContextsBySense: [String: Set<String>] = [:]
                var exposedSenses = Set<String>()

                for lesson in unit.lessons {
                    if !seenLessonIds.insert(lesson.id).inserted {
                        issues.append(.init(
                            severity: .error,
                            code: "duplicate_lesson_id",
                            message: "Duplicate lesson ID: \(lesson.id)"
                        ))
                    }
                    for challenge in lesson.challenges {
                        if !seenChallengeIds.insert(challenge.id).inserted {
                            issues.append(.init(
                                severity: .error,
                                code: "duplicate_challenge_id",
                                message: "Duplicate challenge ID: \(challenge.id)"
                            ))
                        }

                        // Validate challenge payloads
                        switch challenge.payload {
                        case .multipleChoice(let options):
                            if options.count < 2 || options.filter(\.correct).count != 1 {
                                issues.append(.init(
                                    severity: .error,
                                    code: "invalid_multiple_choice",
                                    message: "Challenge \(challenge.id) must have >= 2 options and exactly 1 correct answer."
                                ))
                            }
                        case .ordering(let bank, let answers):
                            if answers.isEmpty || bank.sorted() != answers.sorted() {
                                issues.append(.init(
                                    severity: .error,
                                    code: "invalid_ordering",
                                    message: "Challenge \(challenge.id) word bank does not match correct answers."
                                ))
                            }
                        case .matchingCards(let cards):
                            if cards.count < 2 || Set(cards.map(\.id)).count != cards.count {
                                issues.append(.init(
                                    severity: .error,
                                    code: "invalid_matching",
                                    message: "Challenge \(challenge.id) has invalid or duplicate matching cards."
                                ))
                            }
                        case .freeReply(let prompt):
                            if prompt.acceptedReplies.isEmpty ||
                                VocabularyCatalog.evaluateReply(prompt.exampleReply, acceptedReplies: prompt.acceptedReplies) == .unrecognized {
                                issues.append(.init(
                                    severity: .error,
                                    code: "invalid_free_reply",
                                    message: "Challenge \(challenge.id) example reply does not pass its own evaluator."
                                ))
                            }
                        case .reply(let target):
                            if CafeLesson.Reply.recognize(target.example) != target {
                                issues.append(.init(
                                    severity: .error,
                                    code: "invalid_cafe_reply",
                                    message: "Challenge \(challenge.id) café example reply does not match target."
                                ))
                            }
                        case .exposure(let cards):
                            if cards.isEmpty {
                                issues.append(.init(
                                    severity: .error,
                                    code: "empty_exposure",
                                    message: "Challenge \(challenge.id) has no exposure cards."
                                ))
                            }
                        }

                        for sid in challenge.resolvedAssessedSenseIds {
                            exposedSenses.insert(sid)
                            if challenge.skill == .unaidedComprehension && !challenge.hasRevealingVisualCue {
                                compContextsBySense[sid, default: []].insert(challenge.effectiveContextId)
                            }
                            if challenge.skill == .unaidedProduction && !challenge.hasRevealingVisualCue {
                                prodContextsBySense[sid, default: []].insert(challenge.effectiveContextId)
                            }
                        }
                    }
                }

                // Verify every required sense is reachable to Dikuasai, exists in Kamus, and has offline practice.
                for senseId in unit.requiredSenseIds {
                    guard let sense = VocabularyCatalog.sense(for: senseId) else {
                        issues.append(.init(
                            severity: .error,
                            code: "missing_catalog_sense",
                            message: "Unit \(unit.canonicalId) references unknown sense ID: \(senseId)"
                        ))
                        continue
                    }

                    if sense.reviewStatus.needsReview && seenReview.insert(sense.id).inserted {
                        reviewFlagged.append(sense.id)
                    }

                    let hasDict = dictBySenseId[sense.id] != nil || dictByWord[sense.dictionaryWord.lowercased()] != nil
                    if !hasDict {
                        issues.append(.init(
                            severity: .error,
                            code: "missing_dictionary_entry",
                            message: "Sense \(sense.id) (\(sense.form)) is missing from kamus_jawa_indo.json."
                        ))
                    }

                    if !exposedSenses.contains(sense.id) {
                        issues.append(.init(
                            severity: .error,
                            code: "unintroduced_sense",
                            message: "Required sense \(sense.id) is never introduced in unit \(unit.canonicalId)."
                        ))
                    }

                    let compContexts = compContextsBySense[sense.id] ?? []
                    let prodContexts = prodContextsBySense[sense.id] ?? []
                    if compContexts.isEmpty {
                        issues.append(.init(
                            severity: .error,
                            code: "missing_unaided_comprehension",
                            message: "Required sense \(sense.id) lacks an unaided comprehension check in unit \(unit.canonicalId)."
                        ))
                    }
                    if prodContexts.isEmpty {
                        issues.append(.init(
                            severity: .error,
                            code: "missing_unaided_production",
                            message: "Required sense \(sense.id) lacks an unaided production check in unit \(unit.canonicalId)."
                        ))
                    }
                    let hasDistinctPair = compContexts.contains { c in prodContexts.contains { p in p != c } }
                    if !compContexts.isEmpty && !prodContexts.isEmpty && !hasDistinctPair {
                        issues.append(.init(
                            severity: .error,
                            code: "same_context_mastery_check",
                            message: "Required sense \(sense.id) comprehension and production share the same context ID."
                        ))
                    }

                    if let card = sense.practiceCard {
                        if VocabularyCatalog.evaluateReply(card.exampleReply, acceptedReplies: card.acceptedReplies) == .unrecognized {
                            issues.append(.init(
                                severity: .error,
                                code: "invalid_practice_card",
                                message: "Practice card for \(sense.id) example reply does not match accepted replies."
                            ))
                        }
                        if card.comprehensionOptions.filter(\.correct).count != 1 {
                            issues.append(.init(
                                severity: .error,
                                code: "invalid_practice_comprehension",
                                message: "Practice card for \(sense.id) must have exactly 1 correct comprehension option."
                            ))
                        }
                    } else {
                        issues.append(.init(
                            severity: .error,
                            code: "missing_offline_practice_card",
                            message: "Required sense \(sense.id) has no offline guided practice card."
                        ))
                    }
                }
            }
        }

        return CurriculumValidationReport(issues: issues, reviewFlaggedSenseIds: reviewFlagged)
    }
}
