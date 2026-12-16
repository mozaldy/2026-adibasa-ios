import Foundation
import Testing
@testable import adibasa

@MainActor
struct CurriculumMasteryTests {

    // MARK: - 1. Curriculum Validation & Catalog Integrity

    @Test("Bundled 5-unit course passes full CurriculumValidator with 0 errors and explicit native-review flags")
    func starterCourseValidation() throws {
        let store = DictionaryStore()
        let course = LearningCourse.starter
        let report = CurriculumValidator.validate(course: course, dictionaryEntries: store.entries.flatMap { store.meanings(of: $0) })
        #expect(report.isValid, "Validation errors: \(report.errors.map(\.message))")
        #expect(course.units.count == 5)
        #expect(course.units[0].lessons.count == 6)
        #expect(course.units[0].lessons[1].id == CafeLesson.id)
        #expect(course.units[0].requiredSenseIds.count == 15)
        #expect(course.units.map(\.guidePersonaId) == ["char_wulan", "char_bima", "char_hendra_k", "char_sinta", "char_wulan"])
        #expect(course.units.map(\.handoffPersonaId) == ["char_bima", "char_hendra_k", "char_sinta", "char_wulan", "char_bima"])
        #expect(!report.reviewFlaggedSenseIds.isEmpty)
        #expect(report.reviewFlaggedSenseIds.contains("ar.phrase.gak_usah_legi"))
        #expect(report.reviewFlaggedSenseIds.contains("ar.adj.pedhes"))
    }

    @Test("Validator rejects missing senses, same-context checks, and missing dictionary entries")
    func validatorRejectsBrokenCatalogs() {
        let brokenLesson = Lesson(
            id: "broken_l1",
            order: 1,
            title: "Broken",
            newChallengeCount: 2,
            srsChallengeCount: 0,
            challenges: [
                Challenge(
                    id: "b-1",
                    order: 1,
                    question: "Arti?",
                    instruction: "",
                    type: .multipleChoice,
                    wordToLearn: "durung",
                    payload: .multipleChoice(options: [
                        ChallengeOption(text: "Belum", correct: true),
                        ChallengeOption(text: "Sudah", correct: false),
                    ]),
                    assessedSenseIds: ["ar.adv.durung"],
                    skill: .unaidedComprehension,
                    contextId: "same_ctx",
                    hasRevealingVisualCue: false
                ),
                Challenge(
                    id: "b-2",
                    order: 2,
                    question: "Jawab",
                    instruction: "",
                    type: .freeReply,
                    wordToLearn: "durung",
                    payload: .freeReply(ReplyPrompt(
                        senseId: "ar.adv.durung",
                        speakerPersonaId: "char_bima",
                        settingLabel: "",
                        partnerLine: "Wis ngombe?",
                        partnerTranslation: nil,
                        hint: "",
                        exampleReply: "Durung.",
                        acceptedReplies: ["Durung"],
                        fallbackExplanation: "",
                        accessibleChoices: []
                    )),
                    assessedSenseIds: ["ar.adv.durung"],
                    skill: .unaidedProduction,
                    contextId: "same_ctx",
                    hasRevealingVisualCue: false
                ),
            ]
        )
        let brokenCourse = LearningCourse(
            title: "Broken",
            units: [
                JourneyUnit(
                    id: "u1",
                    canonicalId: "sec/u1",
                    title: "Broken Unit",
                    landscape: .village,
                    lessons: [brokenLesson],
                    communicativeGoal: "Test",
                    guidePersonaId: "char_wulan",
                    requiredSenseIds: ["ar.adv.durung", "ar.nonexistent.sense"]
                ),
            ],
            isOffline: false
        )
        let report = CurriculumValidator.validate(course: brokenCourse, dictionaryEntries: [])
        #expect(!report.isValid)
        let codes = Set(report.errors.map(\.code))
        #expect(codes.contains("same_context_mastery_check"))
        #expect(codes.contains("missing_catalog_sense"))
        #expect(codes.contains("missing_dictionary_entry"))
    }

    // MARK: - 2. Separate Evidence Tracking & Dikuasai Rules

    @Test("Exposure, supported attempts, hints, lookups, visual cues and same-context checks never earn Dikuasai")
    func masteryRequiresUnaidedFreshContextTransfer() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        var progress = UserProgress()

        // 1. Exposure only
        progress = ProgressCalculator.recordEvidence(
            LearningEvidenceEvent(
                id: "ev-exp",
                senseId: "ar.adv.durung",
                activityId: "l1",
                contextId: "ctx_exp",
                skill: .exposure,
                firstAttemptCorrect: true,
                visualCueRevealed: true,
                timestamp: now
            ),
            current: progress
        )
        #expect(progress.masteryRecord(for: "ar.adv.durung").status == .introduced)
        #expect(!progress.isSenseMastered("ar.adv.durung"))

        // 2. Illustrated visual cue (e.g. café glass) -> supported attempt, NOT unaided comprehension
        progress = ProgressCalculator.recordEvidence(
            LearningEvidenceEvent(
                id: "ev-visual",
                senseId: "ar.adv.durung",
                activityId: "cafe-2",
                contextId: "ctx_cafe",
                skill: .unaidedComprehension,
                firstAttemptCorrect: true,
                visualCueRevealed: true,
                timestamp: now.addingTimeInterval(10)
            ),
            current: progress
        )
        #expect(!progress.masteryRecord(for: "ar.adv.durung").hasUnaidedComprehension)
        #expect(progress.masteryRecord(for: "ar.adv.durung").supportedSuccesses == 1)

        // 3. Hinted production -> supported attempt, NOT unaided production
        progress = ProgressCalculator.recordEvidence(
            LearningEvidenceEvent(
                id: "ev-hint",
                senseId: "ar.adv.durung",
                activityId: "cafe-3",
                contextId: "ctx_bima",
                skill: .unaidedProduction,
                firstAttemptCorrect: true,
                hintUsed: true,
                timestamp: now.addingTimeInterval(20)
            ),
            current: progress
        )
        #expect(!progress.masteryRecord(for: "ar.adv.durung").hasUnaidedProduction)
        #expect(progress.masteryRecord(for: "ar.adv.durung").supportedSuccesses == 2)

        // 4. Lookup used -> supported attempt
        progress = ProgressCalculator.recordEvidence(
            LearningEvidenceEvent(
                id: "ev-lookup",
                senseId: "ar.adv.durung",
                activityId: "l4",
                contextId: "ctx_mangan",
                skill: .unaidedComprehension,
                firstAttemptCorrect: true,
                lookupUsed: true,
                timestamp: now.addingTimeInterval(30)
            ),
            current: progress
        )
        #expect(!progress.masteryRecord(for: "ar.adv.durung").hasUnaidedComprehension)

        // 5. Unaided comprehension in ctx_a + unaided production in SAME ctx_a -> still NOT mastered!
        progress = ProgressCalculator.recordEvidence(
            LearningEvidenceEvent(
                id: "ev-comp-a",
                senseId: "ar.adv.durung",
                activityId: "a1",
                contextId: "ctx_a",
                skill: .unaidedComprehension,
                firstAttemptCorrect: true,
                timestamp: now.addingTimeInterval(40)
            ),
            current: progress
        )
        progress = ProgressCalculator.recordEvidence(
            LearningEvidenceEvent(
                id: "ev-prod-a",
                senseId: "ar.adv.durung",
                activityId: "a2",
                contextId: "ctx_a",
                skill: .unaidedProduction,
                firstAttemptCorrect: true,
                timestamp: now.addingTimeInterval(50)
            ),
            current: progress
        )
        #expect(!progress.isSenseMastered("ar.adv.durung"))

        // 6. Unaided production in FRESH ctx_b -> earns Dikuasai and schedules 1-day review!
        progress = ProgressCalculator.recordEvidence(
            LearningEvidenceEvent(
                id: "ev-prod-b",
                senseId: "ar.adv.durung",
                activityId: "b1",
                contextId: "ctx_b",
                skill: .unaidedProduction,
                firstAttemptCorrect: true,
                timestamp: now.addingTimeInterval(60),
                source: .guidedNgobrol
            ),
            current: progress
        )
        let record = progress.masteryRecord(for: "ar.adv.durung")
        #expect(record.isMastered)
        #expect(record.status == .mastered)
        #expect(record.reviewIntervalDays == 1)
        #expect(record.nextReviewAt != nil)
    }

    // MARK: - 3. Unit Gating, Spaced Review & Never Relocking

    @Test("New learners must master all 15 Unit 1 core items to unlock Unit 2; later misses schedule review without relocking")
    func unitMasteryGatingAndNoRelocking() throws {
        let course = LearningCourse.starter
        let unit1 = try #require(course.units.first)
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        var progress = UserProgress()

        #expect(course.accessDecision(forUnitAt: 0, progress: progress).isUnlocked)
        #expect(!course.accessDecision(forUnitAt: 1, progress: progress).isUnlocked)
        #expect(course.accessDecision(forUnitAt: 1, progress: progress).lockReason != nil)

        // Master 14 of 15 items (leaving `ar.adv.durung` unmastered — matching unit.html!).
        for (i, senseId) in unit1.requiredSenseIds.enumerated() where senseId != "ar.adv.durung" {
            progress = ProgressCalculator.recordEvidence(
                LearningEvidenceEvent(
                    id: "c-\(i)",
                    senseId: senseId,
                    activityId: "act-c-\(i)",
                    contextId: "comp-\(senseId)",
                    skill: .unaidedComprehension,
                    firstAttemptCorrect: true,
                    timestamp: now
                ),
                current: progress,
                course: course
            )
            progress = ProgressCalculator.recordEvidence(
                LearningEvidenceEvent(
                    id: "p-\(i)",
                    senseId: senseId,
                    activityId: "act-p-\(i)",
                    contextId: "prod-\(senseId)",
                    skill: .unaidedProduction,
                    firstAttemptCorrect: true,
                    timestamp: now.addingTimeInterval(10)
                ),
                current: progress,
                course: course
            )
        }

        let beforeLast = course.accessDecision(forUnitAt: 1, progress: progress)
        #expect(!beforeLast.isUnlocked)
        #expect(unit1.remainingSenseIds(progress) == ["ar.adv.durung"])
        #expect(beforeLast.lockReason?.contains("durung") == true)

        // Duplicate event for already mastered item cannot unlock Unit 2.
        let dup = ProgressCalculator.recordEvidence(
            LearningEvidenceEvent(
                id: "p-0",
                senseId: unit1.requiredSenseIds[0],
                activityId: "act-p-0",
                contextId: "prod-\(unit1.requiredSenseIds[0])",
                skill: .unaidedProduction,
                firstAttemptCorrect: true,
                timestamp: now.addingTimeInterval(20)
            ),
            current: progress,
            course: course
        )
        #expect(dup == progress)
        #expect(!course.accessDecision(forUnitAt: 1, progress: dup).isUnlocked)

        // Focused retry lesson targets ONLY the 1 remaining item!
        let retry = try #require(course.focusedRetryLesson(for: unit1, progress: progress))
        #expect(retry.title == "Latih 1 kata lagi")
        #expect(Set(retry.taughtSenseIds) == ["ar.adv.durung"])

        // Finish `ar.adv.durung` comprehension in Belajar + production in guided Ngobrol -> unlocks Unit 2!
        progress = ProgressCalculator.recordEvidence(
            LearningEvidenceEvent(
                id: "durung-comp",
                senseId: "ar.adv.durung",
                activityId: "u1-4-4",
                contextId: "u1_s4_comp_durung",
                skill: .unaidedComprehension,
                firstAttemptCorrect: true,
                timestamp: now.addingTimeInterval(30),
                source: .belajar
            ),
            current: progress,
            course: course
        )
        #expect(!course.accessDecision(forUnitAt: 1, progress: progress).isUnlocked)

        progress = ProgressCalculator.recordEvidence(
            LearningEvidenceEvent(
                id: "durung-prod",
                senseId: "ar.adv.durung",
                activityId: "guided-durung",
                contextId: "ngobrol_u1_durung",
                skill: .unaidedProduction,
                firstAttemptCorrect: true,
                timestamp: now.addingTimeInterval(40),
                source: .guidedNgobrol
            ),
            current: progress,
            course: course
        )
        #expect(course.accessDecision(forUnitAt: 0, progress: progress).isCompleted)
        #expect(course.accessDecision(forUnitAt: 1, progress: progress).isUnlocked)
        #expect(progress.completedUnits[unit1.canonicalId] != nil)
        #expect(course.currentUnit(progress) == 1)

        // Delayed recall progression: 1 -> 3 -> 7 -> 14 days
        let day2 = now.addingTimeInterval(2 * 86_400)
        progress = ProgressCalculator.recordEvidence(
            LearningEvidenceEvent(
                id: "recall-1",
                senseId: "ar.adv.durung",
                activityId: "rev-1",
                contextId: "rev_ctx_1",
                skill: .delayedRecall,
                firstAttemptCorrect: true,
                timestamp: day2,
                source: .spacedReview
            ),
            current: progress,
            course: course
        )
        #expect(progress.masteryRecord(for: "ar.adv.durung").reviewIntervalDays == 3)

        // Later miss shortens interval back to 1 day & marks needsRetry, WITHOUT relocking Unit 2!
        let day6 = now.addingTimeInterval(6 * 86_400)
        progress = ProgressCalculator.recordEvidence(
            LearningEvidenceEvent(
                id: "recall-miss",
                senseId: "ar.adv.durung",
                activityId: "rev-2",
                contextId: "rev_ctx_2",
                skill: .delayedRecall,
                firstAttemptCorrect: false,
                timestamp: day6,
                source: .spacedReview
            ),
            current: progress,
            course: course
        )
        let afterMiss = progress.masteryRecord(for: "ar.adv.durung")
        #expect(afterMiss.needsRetry)
        #expect(afterMiss.reviewIntervalDays == 1)
        #expect(afterMiss.isDueForReview(at: day6))
        #expect(course.accessDecision(forUnitAt: 0, progress: progress).isCompleted)
        #expect(course.accessDecision(forUnitAt: 1, progress: progress).isUnlocked)
    }

    // MARK: - 4. Returning Learner Migration & Cross-Device Sync

    @Test("Legacy migration preserves earned access and learned words without fabricating mastery")
    func legacyMigrationAndPreservation() throws {
        let course = LearningCourse.starter
        let now = Date(timeIntervalSince1970: 1_700_000_000)

        // Returning learner finished old Unit 1 lessons (`offline_lesson_1_1_1` & `offline_lesson_1_1_2`)
        // and learned an unambiguous word (`durung`), an ambiguous word (`bakal`), and an unknown legacy word.
        var legacy = UserProgress()
        legacy = ProgressCalculator.applyLessonCompletion(
            current: legacy,
            lessonId: "offline_lesson_1_1_1",
            earnedStars: 3,
            learnedWords: ["piye", "durung", "bakal", "kata_lama_tidak_dikenal"],
            now: now
        ).updatedProgress
        legacy = ProgressCalculator.applyLessonCompletion(
            current: legacy,
            lessonId: "offline_lesson_1_1_2",
            earnedStars: 2,
            learnedWords: ["esuk"],
            now: now
        ).updatedProgress

        let migrated = ProgressCalculator.migrateLegacyProgress(legacy, now: now)
        // Unambiguous words become `.introduced` only — NEVER mastered!
        #expect(migrated.masteryRecord(for: "ar.adv.durung").status == .introduced)
        #expect(!migrated.isSenseMastered("ar.adv.durung"))
        #expect(migrated.masteryRecord(for: "ar.noun.esuk").status == .introduced)
        #expect(!migrated.isSenseMastered("ar.noun.esuk"))
        // Ambiguous (`bakal`) and unknown words stay preserved in `legacyUnresolvedWords` & `learnedWords`.
        #expect(migrated.legacyUnresolvedWords.contains("bakal"))
        #expect(migrated.legacyUnresolvedWords.contains("kata_lama_tidak_dikenal"))
        #expect(migrated.learnedWords.contains("bakal"))
        #expect(migrated.totalStars == 5)
        // Unit 2 stays unlocked for this returning learner!
        #expect(course.accessDecision(forUnitAt: 1, progress: migrated).isUnlocked)
        // Unit 3 remains locked since they never reached Unit 2/3.
        #expect(!course.accessDecision(forUnitAt: 2, progress: migrated).isUnlocked)
    }

    @Test("Cross-device merge combines evidence idempotently without downgrading mastery or unit completion")
    func crossDeviceMergeAndFirestoreRoundTrip() throws {
        let course = LearningCourse.starter
        let unit1 = try #require(course.units.first)
        let t1 = Date(timeIntervalSince1970: 1_700_000_000)
        let t2 = t1.addingTimeInterval(120)

        var deviceA = UserProgress()
        deviceA = ProgressCalculator.recordEvidence(
            LearningEvidenceEvent(
                id: "ev-a-comp",
                senseId: "ar.adv.durung",
                activityId: "u1-4-4",
                contextId: "ctx_comp",
                skill: .unaidedComprehension,
                firstAttemptCorrect: true,
                timestamp: t1
            ),
            current: deviceA
        )

        var deviceB = UserProgress()
        deviceB = ProgressCalculator.recordEvidence(
            LearningEvidenceEvent(
                id: "ev-b-prod",
                senseId: "ar.adv.durung",
                activityId: "guided-durung",
                contextId: "ctx_prod",
                skill: .unaidedProduction,
                firstAttemptCorrect: true,
                timestamp: t2,
                source: .guidedNgobrol
            ),
            current: deviceB
        )
        deviceB.completedUnits[unit1.canonicalId] = UnitCompletionRecord(
            unitKey: unit1.canonicalId,
            catalogRevision: 1,
            completedAt: t2
        )

        let merged = ProgressCalculator.merge(local: deviceA, cloud: deviceB)
        #expect(merged.isSenseMastered("ar.adv.durung"))
        #expect(merged.evidenceEvents.count == 2)
        #expect(merged.completedUnits[unit1.canonicalId] != nil)

        // Merging again is idempotent (no duplicate events).
        let mergedAgain = ProgressCalculator.merge(local: merged, cloud: deviceB)
        #expect(mergedAgain.evidenceEvents.count == 2)

        // Round-trip through FirestoreService encode/decode!
        let encoded = FirestoreService.encodeProgressDictionary(merged)
        let userDoc: [String: Any] = [
            "display_name": "Wulan Learner",
            "persona_character": "Adi",
            "progress": encoded,
        ]
        let decodedUser = try FirestoreService.decodeAppUser(uid: "uid-sync", data: userDoc)
        #expect(decodedUser.progress.isSenseMastered("ar.adv.durung"))
        #expect(decodedUser.progress.completedUnits[unit1.canonicalId]?.catalogRevision == 1)
        #expect(decodedUser.progress.evidenceEvents.count == 2)
    }

    // MARK: - 5. Kamus Phrase Lookup & Ngobrol Learner Context

    @Test("Phrase lookup prefers longest phrase over component words (matur nuwun, gak usah legi, piye kabare)")
    func phraseLookupLongestWins() throws {
        let store = DictionaryStore()
        let hitMatur = store.lookup(word: "matur", inSentence: "Matur nuwun, Cak Rudi!")
        #expect(hitMatur.exactMatch?.senseId == "ar.expr.matur_nuwun")

        let hitLegi = store.lookup(word: "legi", inSentence: "Pesen kopi siji, gak usah legi.")
        #expect(hitLegi.exactMatch?.senseId == "ar.phrase.gak_usah_legi")

        let hitPiye = store.lookup(word: "piye", inSentence: "Piye kabare, Rek?")
        #expect(hitPiye.exactMatch?.senseId == "ar.greeting.piye_kabare")

        // Homonym `bakal` keeps distinct sense IDs in Kamus.
        let bakalEntry = try #require(store.lookup(word: "bakal").exactMatch)
        let bakalMeanings = store.meanings(of: bakalEntry)
        #expect(bakalMeanings.count == 2)
        #expect(Set(bakalMeanings.compactMap(\.senseId)) == ["ar.aux.bakal_akan", "ar.noun.bakal_pakaian"])
    }

    @Test("LearnerChatContext includes known and weak senses while strictly excluding unseen future vocabulary")
    func chatContextExcludesUnseenMaterial() {
        let course = LearningCourse.starter
        var progress = UserProgress()
        // Only expose `Piye kabare?` and miss `apik` so it's weak; Unit 2+ words are unseen.
        progress = ProgressCalculator.recordEvidence(
            LearningEvidenceEvent(
                id: "c1",
                senseId: "ar.greeting.piye_kabare",
                activityId: "1/1/1-1",
                contextId: "exp_1",
                skill: .exposure,
                firstAttemptCorrect: true
            ),
            current: progress
        )
        progress = ProgressCalculator.recordEvidence(
            LearningEvidenceEvent(
                id: "c2",
                senseId: "ar.adj.apik",
                activityId: "1/1/1-3",
                contextId: "comp_apik",
                skill: .unaidedComprehension,
                firstAttemptCorrect: false
            ),
            current: progress
        )

        let ctx = course.learnerChatContext(for: progress)
        #expect(ctx.partnerPersonaId == "char_wulan")
        #expect(ctx.knownSenseIds.contains("ar.greeting.piye_kabare"))
        #expect(ctx.weakSenseIds.contains("ar.adj.apik"))
        // Unseen later-unit words like `segara` or `sepur` must NOT leak into prompt context!
        #expect(!ctx.knownSenseIds.contains("ar.noun.segara"))
        #expect(!ctx.knownSenseIds.contains("ar.noun.sepur"))

        let prompt = AdibasaPromptBuilder.buildSystemPrompt(
            persona: .defaultAdibasa,
            userFacts: ["suka kopi"],
            learnerContext: ctx
        )
        #expect(prompt.contains("Piye kabare?"))
        #expect(prompt.contains("apik"))
        #expect(!prompt.contains("segara"))
        #expect(prompt.contains("jangan memberi nilai"))
    }
}
