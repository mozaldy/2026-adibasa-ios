import SwiftUI

/// Locations use the same 360-point coordinate system as LessonPath.
struct JourneyResident: Identifiable, Equatable {
    let character: RiveCharacterAsset
    let lesson: Int
    let position: CGPoint
    var id: RiveCharacterAsset { character }

    static func cast(for unit: JourneyUnit, unitNumber: Int, height: CGFloat) -> [Self] {
        let pinWulanToCafe = unitNumber == 1 &&
            unit.lessons.indices.contains(1) &&
            unit.lessons[1].id == CafeLesson.id
        let guide = unit.guidePersonaId.flatMap { RiveCharacterAsset.from(personaId: $0) }
        let handoff = unit.handoffPersonaId.flatMap { RiveCharacterAsset.from(personaId: $0) }
        return cast(
            for: unit.landscape,
            count: unit.lessons.count,
            height: height,
            pinned: pinWulanToCafe ? (lesson: 1, character: .wulan) : nil,
            guide: guide,
            handoff: handoff
        )
    }

    static func cast(for landscape: JourneyLandscape, count: Int, height: CGFloat) -> [Self] {
        cast(for: landscape, count: count, height: height, pinned: nil, guide: nil, handoff: nil)
    }

    private static func cast(
        for landscape: JourneyLandscape,
        count: Int,
        height: CGFloat,
        pinned: (lesson: Int, character: RiveCharacterAsset)?,
        guide: RiveCharacterAsset?,
        handoff: RiveCharacterAsset?
    ) -> [Self] {
        var characters: [RiveCharacterAsset] = switch landscape {
        case .village: [.wulan, .cakRudi, .sinta, .bima]
        case .city: [.bima, .sinta, .cakRudi, .wulan]
        case .river: [.cakRudi, .wulan, .bima, .sinta]
        case .mountain: [.sinta, .bima, .wulan, .cakRudi]
        case .beach: [.wulan, .sinta, .bima, .cakRudi]
        }
        // Spread at most four distinct residents across long courses.
        let total = min(count, characters.count)
        guard total > 0 else { return [] }

        // Lead with the unit's assigned guide and place the handoff guest at the last slot.
        if let guide, let idx = characters.firstIndex(of: guide) {
            characters.remove(at: idx)
            characters.insert(guide, at: 0)
        }
        if let handoff, handoff != guide, total >= 2, let idx = characters.firstIndex(of: handoff) {
            characters.remove(at: idx)
            let lastSlot = min(total - 1, characters.count)
            characters.insert(handoff, at: lastSlot)
        }

        var rows = (0..<total).map { slot in
            slot * (count - 1) / max(1, total - 1)
        }
        if let pinned, (0..<count).contains(pinned.lesson) {
            let slot: Int
            if let existing = rows.firstIndex(of: pinned.lesson) {
                slot = existing
            } else {
                slot = min(1, total - 1)
                rows[slot] = pinned.lesson
            }
            if let index = characters.firstIndex(of: pinned.character) {
                characters.remove(at: index)
                characters.insert(pinned.character, at: slot)
            }
        }
        return zip(rows, characters.prefix(total)).map { row, character in
            let left = row.isMultiple(of: 2)
            let y = LessonMapLayout.landmarkY(for: row, height: height)
            let point: CGPoint
            if landscape == .river && left {
                point = CGPoint(x: 39, y: LessonMapLayout.pin(row).y + 20) // near bank, above the waterwheel
            } else if landscape == .beach {
                point = row == 0 ? CGPoint(x: 58, y: y + 1) : CGPoint(x: left ? 57 : 303, y: y - 13)
            } else {
                let inset: CGFloat = landscape == .city ? 119 : 103
                point = CGPoint(x: left ? inset : 360 - inset, y: y + 10)
            }
            return Self(character: character, lesson: row, position: point)
        }
    }
}

/// The map controls placement and visibility. The rig controls the actual gesture.
struct JourneyCharacter: View {
    enum Role {
        case passenger, learner, resident(RiveCharacterAsset)
    }

    let role: Role
    let state: RiveCharacterState
    let moving: Bool
    let size: CGFloat
    var mirrored = false
    @Environment(AppState.self) private var appState
    @State private var visible = false

    private var subject: RiveSubject {
        if case .resident(let asset) = role { return .persona(asset) }
        let user = appState.currentUser
        return .mascot(user.personaCharacter, user.mascotOutfit)
    }

    var body: some View {
        ZStack {
            if case .passenger = role {
                rig(.bust).clipShape(Circle())
            } else {
                Ellipse().fill(.black.opacity(0.18))
                    .frame(width: size * 0.49, height: size * 0.09)
                    .offset(y: size * 0.405)
                rig(.fullBody)
            }
        }
        .frame(width: size, height: size)
        .scaleEffect(x: mirrored ? -1 : 1, y: 1)
        .onScrollVisibilityChange(threshold: 0.01) { visible = $0 }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func rig(_ framing: RiveCharacterView.Framing) -> some View {
        RiveRigView(subject: subject, state: state, framing: framing,
                    moving: moving && visible, mapCharacter: true)
    }
}

struct JourneyResidentView: View {
    let resident: JourneyResident
    let selected: Bool
    let completed: Bool
    let landscape: JourneyLandscape
    let moving: Bool
    let scale: CGFloat

    @State private var visible = false
    @State private var greeting = 0
    @State private var lastGreeting = 0
    @State private var pose: RiveCharacterState = .idle

    var body: some View {
        let active = moving && visible
        let size = 72 * scale
        Button {
            Haptics.light()
            greeting += 1
        } label: {
            ZStack {
                if visible {
                    JourneyCharacter(role: .resident(resident.character), state: active ? pose : .happy,
                                     moving: active, size: size, mirrored: resident.position.x < 180)
                }
            }
            .frame(width: size, height: size)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .allowsHitTesting(moving)
        .accessibilityHidden(!moving)
        .accessibilityLabel("Sapa \(resident.character.displayName)")
        .accessibilityIdentifier("journey.resident.\(resident.character.id)")
        .onScrollVisibilityChange(threshold: 0.01) { visible = $0 }
        .task(id: Reaction(active: active, selected: selected, completed: completed, greeting: greeting)) {
            guard active else { return }
            let tapped = lastGreeting != greeting
            lastGreeting = greeting
            if selected || completed || tapped {
                pose = completed && !tapped ? .celebrating : .waving
                try? await Task.sleep(for: .seconds(1.6))
            }
            while !Task.isCancelled {
                pose = selected ? .happy : .idle
                try? await Task.sleep(for: .seconds(7 + resident.lesson % 5))
                guard !Task.isCancelled else { return }
                switch landscape {
                case .village, .beach: pose = selected ? .waving : .curious
                case .city: pose = RiveCharacterState(isThinking: true, emotion: .curious)
                case .mountain: pose = RiveCharacterState(isListening: true, emotion: .happy)
                case .river: pose = selected ? .celebrating : .waving
                }
                try? await Task.sleep(for: .seconds(1.4))
            }
        }
    }

    private struct Reaction: Equatable {
        let active: Bool
        let selected: Bool
        let completed: Bool
        let greeting: Int
    }
}
