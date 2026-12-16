import Testing
@testable import adibasa

@MainActor
struct LearningCourseTests {
    private let section = OfflineStarterCurriculum.sections[0]
    private let units = OfflineStarterCurriculum.units(for: "offline_sec_1")

    @Test("The starter keeps existing progress keys and has a playable stop in every landscape")
    func starter() {
        let course = LearningCourse.starter
        #expect(course.title == "Basa Jawa Arekan")
        #expect(course.isOffline)
        #expect(course.units.map(\.landscape) == [.village, .city, .river, .mountain, .beach])
        #expect(course.units.allSatisfy { !$0.lessons.isEmpty })
        let lessons = course.units.flatMap(\.lessons)
        #expect(lessons.filter { $0.id != CafeLesson.id }.prefix(4).map(\.id) == [
            "offline_lesson_1_1_1", "offline_lesson_1_1_2", "offline_lesson_1_1_3", "offline_lesson_1_1_4",
        ])
        #expect(Set(lessons.map(\.id)).count == lessons.count)
        let challenges = lessons.flatMap(\.challenges)
        #expect(Set(challenges.map(\.id)).count == challenges.count)
        for lesson in lessons {
            #expect(lesson.newChallengeCount == lesson.challenges.count)
            #expect(!lesson.challenges.isEmpty)
            for challenge in lesson.challenges {
                switch challenge.payload {
                case .exposure(let cards):
                    #expect(!cards.isEmpty)
                case .reply(let target):
                    #expect(challenge.scene == .bima)
                    #expect(CafeLesson.Reply.recognize(target.example) == target)
                case .freeReply(let prompt):
                    #expect(!prompt.acceptedReplies.isEmpty)
                    #expect(VocabularyCatalog.evaluateReply(prompt.exampleReply, acceptedReplies: prompt.acceptedReplies) != .unrecognized)
                case .multipleChoice(let options):
                    #expect(options.count >= 2)
                    #expect(options.filter(\.correct).count == 1)
                case .matchingCards(let cards):
                    #expect(cards.count >= 2)
                    #expect(Set(cards.map(\.id)).count == cards.count)
                case .ordering(let bank, let answers):
                    #expect(!answers.isEmpty)
                    #expect(bank.sorted() == answers.sorted())
                }
            }
        }
    }

    @Test("Legacy order, explicit landscape and deterministic fallback survive unordered reads")
    func flatten() async {
        let second = LearningSection.decode(documentId: "second", data: ["order": 2])
        let course = await LearningCourseLoader(
            sections: { [second, section] },
            units: { current in
                if current.id == second.id {
                    return [.decode(documentId: "shared", data: ["order": 1, "landscape": "unknown"])]
                }
                return [
                    .decode(documentId: "shared", data: ["order": 2]),
                    .decode(documentId: "first", data: ["order": 1, "landscape": "beach"]),
                ]
            },
            lessons: { section, unit in
                [2, 1].map { index in
                    Lesson.decode(
                        documentId: "doc-\(section.order)-\(unit.order)-\(index)",
                        sectionOrder: section.order, unitOrder: unit.order,
                        data: ["order": index, "challenges": [[
                            "order": 1, "type": "multiple_options", "question": "Piye kabare?",
                            "options": [["text": "Apa kabar?", "correct": true], ["text": "Ke mana?", "correct": false]],
                        ]]]
                    )
                }
            }
        ).load()
        #expect(!course.isOffline)
        #expect(course.title == "Basa Jawa Arekan")
        #expect(course.units.map(\.id) == ["first", "\(section.id)/shared", "second/shared"])
        #expect(course.units.map(\.landscape) == [.beach, .city, .river])
        #expect(course.units.flatMap(\.lessons).map(\.id) == [
            "doc-1-1-1", "doc-1-1-2", "doc-1-2-1", "doc-1-2-2", "doc-2-1-1", "doc-2-1-2",
        ])
        #expect(course.units.last?.lessons.first?.challenges.first?.id == "2/1/1-1")
    }

    @Test("A longer route limits simultaneous reads and cycles through landscapes")
    func boundedLoading() async {
        let stops = (1...12).map { LearningUnit.decode(documentId: "stop-\($0)", data: ["order": $0]) }
        let template = OfflineStarterCurriculum.lessons(for: units[0].id)[0]
        var active = 0
        var peak = 0
        let course = await LearningCourseLoader(
            sections: { [section] },
            units: { _ in stops },
            lessons: { _, unit in
                active += 1
                defer { active -= 1 }
                peak = max(peak, active)
                await Task.yield()
                return [Lesson(
                    id: "lesson-\(unit.id)", order: 1, title: template.title,
                    newChallengeCount: template.newChallengeCount, srsChallengeCount: 0,
                    challenges: template.challenges
                )]
            }
        ).load()
        #expect((1...4).contains(peak))
        #expect(course.units.map(\.id) == stops.map(\.id))
        #expect(course.units.suffix(2).map(\.landscape) == [.village, .city])
    }

    enum Failure: CaseIterable { case emptyCourse, emptySection, emptyUnit, emptyLesson, failedRead }

    @Test("Missing or failed reads never produce a shortened course", arguments: Failure.allCases)
    func incomplete(_ failure: Failure) async {
        struct ReadError: Error {}
        let course = await LearningCourseLoader(
            sections: { failure == .emptyCourse ? [] : [section] },
            units: { _ in failure == .emptySection ? [] : units },
            lessons: { section, unit in
                if unit.order == 2 {
                    switch failure {
                    case .emptyUnit: return []
                    case .emptyLesson:
                        return [.decode(documentId: "empty", sectionOrder: section.order, unitOrder: unit.order, data: [:])]
                    case .failedRead: throw ReadError()
                    default: break
                    }
                }
                return OfflineStarterCurriculum.lessons(for: unit.id)
            }
        ).load()
        #expect(course.isOffline)
        #expect(course.units == LearningCourse.starter.units)
    }

    @Test("Cancellation during a read stops subsequent requests")
    func cancellation() async {
        let task = Task {
            await LearningCourseLoader(
                sections: {
                    withUnsafeCurrentTask { $0?.cancel() }
                    return [section]
                },
                units: { _ in
                    Issue.record("Read units after cancellation")
                    return []
                },
                lessons: { _, _ in
                    Issue.record("Read lessons after cancellation")
                    return []
                }
            ).load()
        }
        let course = await task.value
        #expect(course.isOffline)
    }
}

extension LearningCourseTests {
    @Test("Resume after the first lesson, advance on full mastery, and keep the train in place on replay")
    func resumeAndReplay() {
        let course = LearningCourse.starter
        var progress = UserProgress()
        func finish(_ lesson: Lesson) {
            progress = ProgressCalculator.applyLessonCompletion(
                current: progress, lessonId: lesson.id, earnedStars: 2, learnedWords: []
            ).updatedProgress
        }
        func master(_ unit: JourneyUnit) {
            for senseId in unit.requiredSenseIds {
                progress = ProgressCalculator.recordEvidence(
                    LearningEvidenceEvent(
                        senseId: senseId,
                        activityId: "comp-\(senseId)",
                        contextId: "ctx-c-\(senseId)",
                        skill: .unaidedComprehension,
                        firstAttemptCorrect: true
                    ),
                    current: progress,
                    course: course
                )
                progress = ProgressCalculator.recordEvidence(
                    LearningEvidenceEvent(
                        senseId: senseId,
                        activityId: "prod-\(senseId)",
                        contextId: "ctx-p-\(senseId)",
                        skill: .unaidedProduction,
                        firstAttemptCorrect: true
                    ),
                    current: progress,
                    course: course
                )
            }
        }
        let first = course.units[0]
        #expect(course.currentUnit(progress) == 0)
        finish(first.lessons[0])
        #expect(first.nextLesson(progress) == 1)
        #expect(!first.isFinished(progress))
        finish(first.lessons[1])
        #expect(!first.isFinished(progress))
        master(first)
        #expect(first.isFinished(progress))
        #expect(course.currentUnit(progress) == 1)
        finish(first.lessons[0])
        #expect(course.currentUnit(progress) == 1)
        #expect(progress.totalStars == 4)
        for unit in course.units.dropFirst() {
            for lesson in unit.lessons { finish(lesson) }
            master(unit)
        }
        #expect(course.currentUnit(progress) == course.units.count - 1)
    }
}
