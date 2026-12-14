/// Load a complete route before replacing the starter. Skipping a failed stop
/// would change lesson prerequisites and the landscapes of subsequent stops.
@MainActor
struct LearningCourseLoader {
    let sections: () async throws -> [LearningSection]
    let units: (LearningSection) async throws -> [LearningUnit]
    let lessons: (LearningSection, LearningUnit) async throws -> [Lesson]

    private enum LoadError: Error { case incompleteCourse }

    func load() async -> LearningCourse {
        do {
            try Task.checkCancellation()
            let sections = try await sections()
            guard !sections.isEmpty else { return .starter }

            let groups = try await fetch(sections) { section in
                let units = try await self.units(section)
                guard !units.isEmpty else { throw LoadError.incompleteCourse }
                return units.map { (section, $0) }
            }
            let entries = try await fetch(groups.joined()) { section, unit in
                let lessons = try await self.lessons(section, unit)
                guard !lessons.isEmpty, lessons.allSatisfy({ !$0.challenges.isEmpty }) else {
                    throw LoadError.incompleteCourse
                }
                return (section, unit, lessons)
            }
            try Task.checkCancellation()
            return LearningCourse.assemble(entries, isOffline: false)
        } catch {
            return .starter
        }
    }

    /// Keep at most four queries in flight, even for a large legacy curriculum.
    /// Assembly restores the curriculum order once all reads have succeeded.
    private func fetch<Inputs: Sequence, Output: Sendable>(
        _ inputs: Inputs,
        read: @escaping @MainActor (Inputs.Element) async throws -> Output
    ) async throws -> [Output] where Inputs.Element: Sendable {
        try await withThrowingTaskGroup(of: Output.self) { group in
            var results: [Output] = []
            var pending = 0
            for input in inputs {
                if pending == 4, let result = try await group.next() {
                    results.append(result)
                    pending -= 1
                }
                try Task.checkCancellation()
                group.addTask {
                    try Task.checkCancellation()
                    return try await read(input)
                }
                pending += 1
            }
            for try await result in group {
                results.append(result)
            }
            return results
        }
    }
}
