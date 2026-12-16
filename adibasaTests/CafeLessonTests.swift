import Foundation
import RiveRuntime
import Testing
@testable import adibasa

@MainActor
struct CafeLessonTests {
    @Test("One authored café lesson follows the opening stop, even across remote refreshes")
    func integration() throws {
        let course = LearningCourse.starter
        let unit = try #require(course.units.first)
        #expect(unit.lessons[1] == CafeLesson.lesson)
        #expect(course.includingCafe().units == course.units)
        let remote = LearningCourse(title: "Test", units: [
            JourneyUnit(id: "remote", title: "Remote", landscape: .city, lessons: [unit.lessons[0], unit.lessons[2]])
        ], isOffline: false).includingCafe()
        #expect(!remote.isOffline)
        #expect(remote.units.first?.lessons == [unit.lessons[0], CafeLesson.lesson, unit.lessons[2]])
        var progress = UserProgress()
        for lesson in unit.lessons where lesson.id != CafeLesson.id {
            progress = ProgressCalculator.applyLessonCompletion(
                current: progress, lessonId: lesson.id, earnedStars: 2, learnedWords: []
            ).updatedProgress
        }
        #expect(unit.isFinished(progress))
        #expect(course.currentUnit(progress) == 1)
        #expect(progress.lessonProgress[CafeLesson.id] == nil)
    }

    @Test("Both illustrated answers and the unseen reply stay linked to Kamus")
    func catalog() throws {
        let challenges = CafeLesson.lesson.challenges
        #expect(challenges.compactMap(\.scene) == [.already, .notYet, .bima])
        #expect(challenges.compactMap(\.wordToLearn) == ["wis", "durung", "ngombe"])
        let dictionary = DictionaryStore()
        for challenge in challenges {
            let word = try #require(challenge.wordToLearn)
            let entry = try #require(dictionary.lookup(word: word).exactMatch)
            #expect(entry.id == word)
            let scene = try #require(CafeLesson.replay(for: word))
            #expect(scene.reply != nil)
            let goal = try #require(CafeLesson.practice(for: word))
            #expect(CafeLesson.practiceLesson(goal).challenges.first?.scene == .bima)
        }
        #expect(CafeLesson.Scene.bima.reply == nil)
        #expect(CafeLesson.replay(for: "omah") == nil)
    }

    @Test("Recognize complete replies only, including common spelling, spacing and punctuation")
    func grading() {
        for reply in ["Wis!", " wes ", "Aku wis ngombe.", "WES ngombe"] {
            #expect(CafeLesson.Reply.recognize(reply) == .already)
        }
        for reply in ["durung", "DURUNG.", "aku durung", "Aku  durung ngombe!"] {
            #expect(CafeLesson.Reply.recognize(reply) == .notYet)
        }
        for reply in ["", "ngombe", "wis durung", "durung mangan", "gak wis", "durung?", "wisata"] {
            #expect(CafeLesson.Reply.recognize(reply) == nil)
        }
    }

    @Test("Scene metadata is optional for legacy lesson documents")
    func decoding() throws {
        let base: [String: Any] = ["order": 1, "question": "Jawab Bima", "type": "reply",
                                   "scene": "cafe_bima", "expected_reply": "durung"]
        let reply = try #require(Challenge.decode(lessonLogicalId: "remote", data: base))
        #expect(reply.payload == .reply(.notYet))
        #expect(reply.scene == .bima)
        let legacy = Challenge.decode(lessonLogicalId: "remote", data: ["scene": "future_scene"])
        #expect(legacy?.scene == nil)
    }

    @Test("Wulan's café rig accepts the sip input and returns to a paused smile")
    func sipRig() throws {
        let subject = RiveSubject.cafeWulan
        let controller = try #require(RiveRigController(subject: subject))
        let player = controller.player
        let view = player.createRiveView()
        let machine = try #require(player.riveModel?.stateMachine)
        controller.apply(subject: subject, state: .init(isSipping: true), moving: true)
        view.advance(delta: 0.01)
        #expect(machine.getBool("isSipping").value())
        view.advance(delta: 0.55)
        controller.apply(subject: subject, state: .happy, moving: false)
        #expect(!machine.getBool("isSipping").value())
        #expect(machine.getNumber("emotion").value() == 1)
        #expect(!player.isPlaying)
    }
}
