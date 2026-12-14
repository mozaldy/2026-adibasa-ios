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
        return assemble(entries, isOffline: true)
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
        !lessons.isEmpty && finishedCount(progress) == lessons.count
    }

    func nextLesson(_ progress: UserProgress) -> Int {
        lessons.firstIndex { progress.lessonProgress[$0.id] == nil } ?? 0
    }
}

extension LearningCourse {
    func currentUnit(_ progress: UserProgress) -> Int {
        units.firstIndex { !$0.isFinished(progress) } ?? max(0, units.count - 1)
    }
}
