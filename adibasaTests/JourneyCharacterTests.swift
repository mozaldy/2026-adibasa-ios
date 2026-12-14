import Foundation
import RiveRuntime
import Testing
@testable import adibasa

@MainActor
struct JourneyCharacterTests {
    @Test("Residents keep a distinct landmark and clear the lesson pins")
    func layout() {
        var starterCast = Set<RiveCharacterAsset>()
        for landscape in JourneyLandscape.allCases {
            for count in [0, 1, 2, 3, 4, 5, 12, 80] {
                let height = LessonMapLayout.minimumHeight(count: count)
                let cast = JourneyResident.cast(for: landscape, count: count, height: height)
                #expect(cast.count == min(count, 4))
                #expect(Set(cast.map(\.character)).count == cast.count)
                #expect(Set(cast.map(\.lesson)).count == cast.count)
                if count == 1 { starterCast.formUnion(cast.map(\.character)) }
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
        #expect(starterCast == Set(RiveCharacterAsset.allCases))
    }

    @Test("All four chat rigs wave, return to chat, and accept input while paused")
    func residents() throws {
        for asset in RiveCharacterAsset.allCases {
            let subject = RiveSubject.persona(asset)
            let controller = try #require(RiveRigController(subject: subject))
            let player = controller.player
            let view = player.createRiveView()
            let machine = try #require(player.riveModel?.stateMachine)
            controller.apply(subject: subject, state: .waving, moving: true)
            #expect(player.isPlaying)
            view.advance(delta: 0.01)
            #expect(machine.stateChanges().contains("wave"))
            controller.apply(subject: subject, state: .idle, moving: false)
            #expect(!player.isPlaying)
            controller.apply(subject: subject, state: .init(isTalking: true), moving: true)
            view.advance(delta: 0.01)
            #expect(machine.stateChanges().contains("talking"))
            controller.setMoving(false)
            #expect(!player.isPlaying)
        }
    }

    @Test("The passenger walks off the train with the same wardrobe and stops on pause")
    func traveler() throws {
        var outfit = MascotOutfit.default
        outfit.bajuStyle = .jerseySuroboyo
        outfit.sepatuStyle = .sneakers
        let subject = RiveSubject.mascot(.king, outfit)
        let controller = try #require(RiveRigController(subject: subject))
        let player = controller.player
        let view = player.createRiveView()
        let machine = try #require(player.riveModel?.stateMachine)
        controller.apply(subject: subject, state: .riding, moving: true)
        view.advance(delta: 0.01)
        #expect(machine.stateChanges().contains("ride"))
        view.advance(delta: 0.2)
        controller.apply(subject: subject, state: .walking, moving: true)
        view.advance(delta: 0.01)
        #expect(machine.stateChanges().contains("walk"))
        #expect(machine.getNumber("character").value() == 2)
        #expect(machine.getNumber("bajuStyle").value() == 3)
        #expect(machine.getNumber("sepatuStyle").value() == 1)
        controller.apply(subject: subject, state: .celebrating, moving: false)
        #expect(!player.isPlaying)
        #expect(machine.getNumber("journeyPose").value() == 0)
        #expect(machine.getNumber("emotion").value() == 2)
    }
}
