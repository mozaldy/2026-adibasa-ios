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
    let title: String
    let landscape: JourneyLandscape
    let lessons: [Lesson]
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
            return JourneyUnit(
                id: id,
                title: unit.title,
                landscape: unit.landscape ?? landscapes[index % landscapes.count],
                lessons: entry.lessons.sorted { ($0.order, $0.id) < ($1.order, $1.id) }
            )
        }
        return LearningCourse(title: "Basa Jawa Arekan", units: units, isOffline: isOffline)
    }
}

extension JourneyUnit {
    func finishedCount(_ progress: UserProgress) -> Int {
        lessons.count { progress.lessonProgress[$0.id] != nil }
    }

    func isFinished(_ progress: UserProgress) -> Bool {
        // Completing the published route before the café was added earned
        // a passport stamp. Keep that stamp without manufacturing a result,
        // only when a later original lesson in the unit is already complete.
        !lessons.isEmpty && lessons.indices.allSatisfy { index in
            progress.lessonProgress[lessons[index].id] != nil ||
                isLegacyBypassedCafe(at: index, progress: progress)
        }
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
    func currentUnit(_ progress: UserProgress) -> Int {
        units.indices.first { index in
            !isUnitFinished(at: index, progress: progress)
        } ?? max(0, units.count - 1)
    }

    func isUnitFinished(at index: Int, progress: UserProgress) -> Bool {
        guard units.indices.contains(index) else { return false }
        let unit = units[index]
        if unit.isFinished(progress) { return true }
        guard unit.lessons.contains(where: { $0.id != CafeLesson.id }),
              unit.lessons.allSatisfy({
                  progress.lessonProgress[$0.id] != nil || $0.id == CafeLesson.id
              }) else {
            return false
        }
        return units.dropFirst(index + 1).contains { laterUnit in
            laterUnit.lessons.contains {
                $0.id != CafeLesson.id && progress.lessonProgress[$0.id] != nil
            }
        }
    }
}
