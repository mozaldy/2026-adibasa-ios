import CoreGraphics
import Foundation
import Testing
@testable import adibasa

@MainActor
struct CafeJourneyTests {
    private func makeLesson(_ id: String, order: Int) -> Lesson {
        Lesson(
            id: id,
            order: order,
            title: "Lesson \(id)",
            newChallengeCount: 1,
            srsChallengeCount: 0,
            challenges: [
                Challenge(
                    id: "\(id)-1",
                    order: 1,
                    question: "Piye kabare?",
                    instruction: "Pilih arti",
                    type: .multipleChoice,
                    wordToLearn: "piye",
                    payload: .multipleChoice(options: [
                        ChallengeOption(text: "Bagaimana kabar?", correct: true),
                        ChallengeOption(text: "Ke mana?", correct: false),
                    ])
                ),
            ]
        )
    }

    private func complete(_ lessonIds: [String], on base: UserProgress = UserProgress()) -> UserProgress {
        lessonIds.reduce(base) { progress, id in
            ProgressCalculator.applyLessonCompletion(
                current: progress,
                lessonId: id,
                earnedStars: 2,
                learnedWords: []
            ).updatedProgress
        }
    }

    @Test("Starter Unit 1 pins Wulan to the café stop while preserving distinct residents and positions")
    func starterUnit1PinsWulanToCafe() throws {
        let course = LearningCourse.starter
        let unit = try #require(course.units.first)
        #expect(unit.lessons.count == 3)
        #expect(unit.lessons[1].id == CafeLesson.id)

        let height = LessonMapLayout.minimumHeight(count: unit.lessons.count)
        let cast = JourneyResident.cast(for: unit, unitNumber: 1, height: height)
        let baseline = JourneyResident.cast(for: unit.landscape, count: unit.lessons.count, height: height)

        #expect(cast.map(\.character) == [.cakRudi, .wulan, .sinta])
        #expect(cast.map(\.lesson) == [0, 1, 2])
        #expect(cast.map(\.position) == baseline.map(\.position))
    }

    @Test("Unit 1 café guide arrangement keeps Wulan at lesson 2 and clears all pins across landscapes and lengths")
    func guideArrangementAcrossLandscapesAndLengths() throws {
        for landscape in JourneyLandscape.allCases {
            for originalCount in [1, 2, 3, 4, 5, 6, 11, 79] {
                let originals = (1...originalCount).map { makeLesson("orig-\($0)", order: $0) }
                let course = LearningCourse(
                    title: "Test",
                    units: [JourneyUnit(id: "u1", title: "Unit 1", landscape: landscape, lessons: originals)],
                    isOffline: false
                ).includingCafe()
                let unit = try #require(course.units.first)
                let count = unit.lessons.count
                #expect(count == originalCount + 1)
                #expect(unit.lessons[1].id == CafeLesson.id)

                let height = LessonMapLayout.minimumHeight(count: count)
                let cast = JourneyResident.cast(for: unit, unitNumber: 1, height: height)

                #expect(cast.count == min(count, 4))
                #expect(Set(cast.map(\.character)).count == cast.count)
                #expect(Set(cast.map(\.lesson)).count == cast.count)
                let cafeResident = try #require(cast.first { $0.lesson == 1 })
                #expect(cafeResident.character == .wulan)

                for resident in cast {
                    let p = resident.position
                    #expect((0..<count).contains(resident.lesson))
                    #expect(p.x >= 36 && p.x <= 324)
                    #expect(p.y + 36 <= height)
                    for index in 0..<count {
                        let pin = LessonMapLayout.pin(index)
                        #expect(hypot(p.x - pin.x, p.y - pin.y) >= 66)
                    }
                    for other in cast where other.id != resident.id {
                        let q = other.position
                        #expect(abs(p.x - q.x) >= 72 || abs(p.y - q.y) >= 72)
                    }
                }
            }
        }
    }

    @Test("Default guide arrangement is preserved for later units and courses without a Unit 1 lesson 2 café")
    func defaultGuideArrangementPreserved() {
        let starter = LearningCourse.starter
        for (offset, unit) in starter.units.dropFirst().enumerated() {
            let number = offset + 2
            let height = LessonMapLayout.minimumHeight(count: unit.lessons.count)
            #expect(
                JourneyResident.cast(for: unit, unitNumber: number, height: height) ==
                    JourneyResident.cast(for: unit.landscape, count: unit.lessons.count, height: height)
            )
        }

        let noCafe = JourneyUnit(
            id: "u1",
            title: "No Cafe",
            landscape: .village,
            lessons: [makeLesson("l1", order: 1), makeLesson("l2", order: 2), makeLesson("l3", order: 3)]
        )
        let cafeAtThird = JourneyUnit(
            id: "u1-late",
            title: "Late Cafe",
            landscape: .village,
            lessons: [makeLesson("l1", order: 1), makeLesson("l2", order: 2), CafeLesson.lesson]
        )
        let cafeInUnit2 = JourneyUnit(
            id: "u2",
            title: "Unit 2",
            landscape: .village,
            lessons: [makeLesson("l1", order: 1), CafeLesson.lesson, makeLesson("l2", order: 2)]
        )
        let empty = JourneyUnit(id: "empty", title: "Empty", landscape: .village, lessons: [])

        for (unit, number) in [(noCafe, 1), (cafeAtThird, 1), (cafeInUnit2, 2), (empty, 1)] {
            let height = LessonMapLayout.minimumHeight(count: unit.lessons.count)
            #expect(
                JourneyResident.cast(for: unit, unitNumber: number, height: height) ==
                    JourneyResident.cast(for: unit.landscape, count: unit.lessons.count, height: height)
            )
        }
    }

    @Test("New learners encounter the café as step 2 and must finish it before subsequent lessons")
    func newLearnerProgressionRequiresCafe() throws {
        let course = LearningCourse.starter
        let unit = try #require(course.units.first)
        #expect(unit.lessons.map(\.id) == [
            "offline_lesson_1_1_1", CafeLesson.id, "offline_lesson_1_1_2",
        ])

        var progress = UserProgress()
        #expect(course.currentUnit(progress) == 0)
        #expect(unit.nextLesson(progress) == 0)
        #expect(!unit.isFinished(progress))
        #expect(!unit.isLessonLocked(at: 0, progress: progress))
        #expect(unit.isLessonLocked(at: 1, progress: progress))
        #expect(unit.isLessonLocked(at: 2, progress: progress))

        progress = complete([unit.lessons[0].id], on: progress)
        #expect(course.currentUnit(progress) == 0)
        #expect(unit.nextLesson(progress) == 1)
        #expect(!unit.isFinished(progress))
        #expect(!unit.isLessonLocked(at: 0, progress: progress))
        #expect(!unit.isLessonLocked(at: 1, progress: progress))
        #expect(unit.isLessonLocked(at: 2, progress: progress))

        progress = complete([CafeLesson.id], on: progress)
        #expect(course.currentUnit(progress) == 0)
        #expect(unit.nextLesson(progress) == 2)
        #expect(!unit.isFinished(progress))
        #expect(!unit.isLessonLocked(at: 2, progress: progress))

        progress = complete([unit.lessons[2].id], on: progress)
        #expect(unit.isFinished(progress))
        #expect(course.currentUnit(progress) == 1)
    }

    @Test("Returning learners keep earned stamps and unblocked routes without synthetic café completion")
    func returningLearnerProgressAndUnlocking() throws {
        let starter = LearningCourse.starter
        let unit1 = try #require(starter.units.first)
        let legacyComplete = complete(["offline_lesson_1_1_1", "offline_lesson_1_1_2"])

        #expect(unit1.isFinished(legacyComplete))
        #expect(starter.currentUnit(legacyComplete) == 1)
        #expect(legacyComplete.lessonProgress[CafeLesson.id] == nil)
        #expect(!unit1.isLessonLocked(at: 0, progress: legacyComplete))
        #expect(!unit1.isLessonLocked(at: 1, progress: legacyComplete))
        #expect(!unit1.isLessonLocked(at: 2, progress: legacyComplete))
        #expect(unit1.nextLesson(legacyComplete) == 1)

        // Mid-unit returning learner on a 4-original-lesson Unit 1 ([L1, Cafe, L2, L3, L4]).
        let longCourse = LearningCourse(
            title: "Long",
            units: [
                JourneyUnit(
                    id: "u1",
                    title: "Unit 1",
                    landscape: .village,
                    lessons: [
                        makeLesson("l1", order: 1),
                        makeLesson("l2", order: 2),
                        makeLesson("l3", order: 3),
                        makeLesson("l4", order: 4),
                    ]
                ),
                JourneyUnit(id: "u2", title: "Unit 2", landscape: .city, lessons: [makeLesson("u2l1", order: 1)]),
            ],
            isOffline: false
        ).includingCafe()
        let longUnit = try #require(longCourse.units.first)
        #expect(longUnit.lessons.map(\.id) == ["l1", CafeLesson.id, "l2", "l3", "l4"])

        var midProgress = complete(["l1", "l2"])
        #expect(!longUnit.isFinished(midProgress))
        #expect(longCourse.currentUnit(midProgress) == 0)
        #expect(longUnit.nextLesson(midProgress) == 3)
        #expect(!longUnit.isLessonLocked(at: 0, progress: midProgress))
        #expect(!longUnit.isLessonLocked(at: 1, progress: midProgress))
        #expect(!longUnit.isLessonLocked(at: 2, progress: midProgress))
        #expect(!longUnit.isLessonLocked(at: 3, progress: midProgress))
        #expect(longUnit.isLessonLocked(at: 4, progress: midProgress))

        midProgress = complete(["l3"], on: midProgress)
        #expect(!longUnit.isFinished(midProgress))
        #expect(longUnit.nextLesson(midProgress) == 4)
        #expect(!longUnit.isLessonLocked(at: 4, progress: midProgress))

        midProgress = complete(["l4"], on: midProgress)
        #expect(longUnit.isFinished(midProgress))
        #expect(longCourse.currentUnit(midProgress) == 1)
        #expect(longUnit.nextLesson(midProgress) == 1)

        // Out-of-order later completion (L1 and L3 done) unlocks L2 without requiring café.
        let skippedL2 = complete(["l1", "l3"])
        #expect(!longUnit.isFinished(skippedL2))
        #expect(!longUnit.isLessonLocked(at: 2, progress: skippedL2))
        #expect(longUnit.nextLesson(skippedL2) == 2)

        // Completing a later lesson without lesson 1 does not finish the unit or unlock café.
        let missingFirst = complete(["offline_lesson_1_1_2"])
        #expect(!unit1.isFinished(missingFirst))
        #expect(unit1.nextLesson(missingFirst) == 0)
        #expect(unit1.isLessonLocked(at: 1, progress: missingFirst))
        #expect(!unit1.isLessonLocked(at: 2, progress: missingFirst))
    }

    @Test("Café at the end of a unit does not satisfy completion when no later original lesson is complete")
    func cafeAtEndRequiresCompletion() {
        let trailingCafe = JourneyUnit(
            id: "u1",
            title: "Trailing",
            landscape: .village,
            lessons: [makeLesson("l1", order: 1), makeLesson("l2", order: 2), CafeLesson.lesson]
        )
        let withoutCafe = complete(["l1", "l2"])
        #expect(!trailingCafe.isFinished(withoutCafe))
        #expect(trailingCafe.nextLesson(withoutCafe) == 2)
        #expect(!trailingCafe.isLessonLocked(at: 2, progress: withoutCafe))

        let withCafe = complete([CafeLesson.id], on: withoutCafe)
        #expect(trailingCafe.isFinished(withCafe))

        let onlyCafe = JourneyUnit(id: "cafe-only", title: "Cafe Only", landscape: .city, lessons: [CafeLesson.lesson])
        #expect(!onlyCafe.isFinished(UserProgress()))
        #expect(onlyCafe.isFinished(complete([CafeLesson.id])))
    }

    @Test("One-original-lesson course requires café for new learners and respects later-unit legacy progress")
    func oneOriginalLessonCourseEdgeCases() throws {
        let singleUnitCourse = LearningCourse(
            title: "Short",
            units: [JourneyUnit(id: "u1", title: "Unit 1", landscape: .village, lessons: [makeLesson("orig-1", order: 1)])],
            isOffline: false
        ).includingCafe()
        let singleUnit = try #require(singleUnitCourse.units.first)
        #expect(singleUnit.lessons.map(\.id) == ["orig-1", CafeLesson.id])

        // Guide arrangement on a 2-lesson one-original-lesson Unit 1 pins Wulan to café.
        let height = LessonMapLayout.minimumHeight(count: singleUnit.lessons.count)
        let cast = JourneyResident.cast(for: singleUnit, unitNumber: 1, height: height)
        #expect(cast.map(\.character) == [.cakRudi, .wulan])
        #expect(cast.map(\.lesson) == [0, 1])

        // New learner completing the only original lesson still encounters café as step 2.
        let afterFirst = complete(["orig-1"])
        #expect(!singleUnit.isFinished(afterFirst))
        #expect(!singleUnitCourse.isUnitFinished(at: 0, progress: afterFirst))
        #expect(singleUnit.nextLesson(afterFirst) == 1)
        #expect(!singleUnit.isLessonLocked(at: 1, progress: afterFirst))
        #expect(singleUnitCourse.currentUnit(afterFirst) == 0)

        let afterCafe = complete([CafeLesson.id], on: afterFirst)
        #expect(singleUnit.isFinished(afterCafe))
        #expect(singleUnitCourse.isUnitFinished(at: 0, progress: afterCafe))
        #expect(singleUnit.finishedCount(afterCafe) == 2)

        // Multi-unit course whose Unit 1 originally had one lesson.
        let multiUnitCourse = LearningCourse(
            title: "Multi",
            units: [
                JourneyUnit(id: "u1", title: "Unit 1", landscape: .village, lessons: [makeLesson("u1-1", order: 1)]),
                JourneyUnit(id: "u2", title: "Unit 2", landscape: .city, lessons: [makeLesson("u2-1", order: 1)]),
                JourneyUnit(id: "u3", title: "Unit 3", landscape: .river, lessons: [makeLesson("u3-1", order: 1)]),
            ],
            isOffline: false
        ).includingCafe()
        let firstUnit = try #require(multiUnitCourse.units.first)

        // New learner after Unit 1 lesson 1 stays on Unit 1 for café.
        let newLearner = complete(["u1-1"])
        #expect(!firstUnit.isFinished(newLearner))
        #expect(!multiUnitCourse.isUnitFinished(at: 0, progress: newLearner))
        #expect(multiUnitCourse.currentUnit(newLearner) == 0)

        // Returning learner who already progressed into Unit 2 keeps Unit 1 finished
        // without manufacturing a café completion or progress entry.
        let returningLearner = complete(["u1-1", "u2-1"])
        #expect(multiUnitCourse.isUnitFinished(at: 0, progress: returningLearner))
        #expect(multiUnitCourse.isUnitFinished(at: 1, progress: returningLearner))
        #expect(!multiUnitCourse.isUnitFinished(at: 2, progress: returningLearner))
        #expect(returningLearner.lessonProgress[CafeLesson.id] == nil)
        #expect(firstUnit.finishedCount(returningLearner) == 1)
        #expect(multiUnitCourse.currentUnit(returningLearner) == 2)
        #expect(!firstUnit.isLessonLocked(at: 1, progress: returningLearner))

        // Jumping to Unit 2 without finishing Unit 1 lesson 1 keeps currentUnit at Unit 1.
        let skippedUnit1 = complete(["u2-1"])
        #expect(!multiUnitCourse.isUnitFinished(at: 0, progress: skippedUnit1))
        #expect(multiUnitCourse.currentUnit(skippedUnit1) == 0)
    }
}
