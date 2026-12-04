import Foundation

nonisolated struct UserProgress: Codable, Hashable, Sendable {
    var currentStreak: Int = 0
    var highestStreak: Int = 0
    var totalStars: Int = 0
    var lessonProgress: [String: LessonProgress] = [:]
    var learnedWords: [String] = []
    var lastActivityDate: Date? = nil

    enum CodingKeys: String, CodingKey {
        case currentStreak = "current_streak"
        case highestStreak = "highest_streak"
        case totalStars = "total_stars"
        case lessonProgress = "lesson_progress"
        case learnedWords = "learned_words"
        case lastActivityDate = "last_activity_date"
    }

    init(
        currentStreak: Int = 0,
        highestStreak: Int = 0,
        totalStars: Int = 0,
        lessonProgress: [String: LessonProgress] = [:],
        learnedWords: [String] = [],
        lastActivityDate: Date? = nil
    ) {
        self.currentStreak = currentStreak
        self.highestStreak = highestStreak
        self.totalStars = totalStars
        self.lessonProgress = lessonProgress
        self.learnedWords = learnedWords
        self.lastActivityDate = lastActivityDate
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.currentStreak = try c.decodeIfPresent(Int.self, forKey: .currentStreak) ?? 0
        self.highestStreak = try c.decodeIfPresent(Int.self, forKey: .highestStreak) ?? 0
        self.totalStars = try c.decodeIfPresent(Int.self, forKey: .totalStars) ?? 0
        self.lessonProgress = try c.decodeIfPresent([String: LessonProgress].self, forKey: .lessonProgress) ?? [:]
        self.learnedWords = try c.decodeIfPresent([String].self, forKey: .learnedWords) ?? []
        self.lastActivityDate = try c.decodeIfPresent(Date.self, forKey: .lastActivityDate)
    }
}

nonisolated struct LessonProgress: Codable, Hashable, Sendable {
    var stars: Int
    var completedAt: Date
    var lastAttemptAt: Date
    var attemptCount: Int

    enum CodingKeys: String, CodingKey {
        case stars
        case completedAt = "completed_at"
        case lastAttemptAt = "last_attempt_at"
        case attemptCount = "attempt_count"
    }

    init(stars: Int, completedAt: Date, lastAttemptAt: Date, attemptCount: Int) {
        self.stars = stars
        self.completedAt = completedAt
        self.lastAttemptAt = lastAttemptAt
        self.attemptCount = attemptCount
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.stars = try c.decodeIfPresent(Int.self, forKey: .stars) ?? 0
        self.completedAt = try c.decodeIfPresent(Date.self, forKey: .completedAt) ?? Date()
        self.lastAttemptAt = try c.decodeIfPresent(Date.self, forKey: .lastAttemptAt) ?? Date()
        self.attemptCount = try c.decodeIfPresent(Int.self, forKey: .attemptCount) ?? 1
    }
}

/// Pure, unit-testable progress update calculator that fixes all v1 bugs:
/// 1. Prevents infinite star farming on replay (only adds delta above previous best).
/// 2. Preserves highest star rating per lesson (never downgrades a 3-star lesson on replay).
/// 3. Increments streak at most once per calendar day (resets if a day is missed).
nonisolated struct ProgressUpdateOutcome: Equatable, Sendable {
    let updatedProgress: UserProgress
    let lessonProgress: LessonProgress
    let starsDelta: Int
    let streakIncremented: Bool
    let newWordsAdded: [String]
}

nonisolated enum ProgressCalculator {
    static func starsForAccuracy(correctCount: Int, totalCount: Int) -> Int {
        guard totalCount > 0, correctCount > 0 else { return 0 }
        let ratio = Double(correctCount) / Double(totalCount)
        if ratio >= 0.90 { return 3 }
        if ratio >= 0.65 { return 2 }
        return 1
    }

    static func applyLessonCompletion(
        current: UserProgress,
        lessonId: String,
        earnedStars: Int,
        learnedWords: [String],
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> ProgressUpdateOutcome {
        let clampedStars = max(0, min(3, earnedStars))
        var next = current

        let existing = current.lessonProgress[lessonId]
        let previousBest = existing?.stars ?? 0
        let bestStars = max(previousBest, clampedStars)
        let starsDelta = max(0, bestStars - previousBest)

        let updatedLesson = LessonProgress(
            stars: bestStars,
            completedAt: existing?.completedAt ?? now,
            lastAttemptAt: now,
            attemptCount: (existing?.attemptCount ?? 0) + 1
        )

        next.lessonProgress[lessonId] = updatedLesson
        next.totalStars = max(0, current.totalStars + starsDelta)

        // Calendar-day streak update
        let streakIncremented: Bool
        if let lastDate = current.lastActivityDate {
            if calendar.isDate(lastDate, inSameDayAs: now) {
                // Already practiced today — keep current streak (min 1 if somehow 0)
                if next.currentStreak == 0 {
                    next.currentStreak = 1
                    streakIncremented = true
                } else {
                    streakIncremented = false
                }
            } else if let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
                      calendar.isDate(lastDate, inSameDayAs: yesterday) {
                next.currentStreak = max(1, current.currentStreak + 1)
                streakIncremented = true
            } else if lastDate < now {
                next.currentStreak = 1
                streakIncremented = true
            } else {
                streakIncremented = false
            }
        } else {
            next.currentStreak = 1
            streakIncremented = true
        }

        next.highestStreak = max(current.highestStreak, next.currentStreak)
        next.lastActivityDate = now

        // Deduplicated learned words
        var existingSet = Set(current.learnedWords.map { $0.lowercased() })
        var added: [String] = []
        for rawWord in learnedWords {
            let trimmed = rawWord.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            let key = trimmed.lowercased()
            if existingSet.insert(key).inserted {
                next.learnedWords.append(trimmed)
                added.append(trimmed)
            }
        }

        return ProgressUpdateOutcome(
            updatedProgress: next,
            lessonProgress: updatedLesson,
            starsDelta: starsDelta,
            streakIncremented: streakIncremented,
            newWordsAdded: added
        )
    }

    /// Merges local guest progress into cloud progress when a user signs in so local work isn't lost.
    static func merge(local: UserProgress, cloud: UserProgress) -> UserProgress {
        var merged = cloud
        var mergedLessons = cloud.lessonProgress
        var totalFromLessonsDelta = 0

        for (lessonId, localLP) in local.lessonProgress {
            if let cloudLP = mergedLessons[lessonId] {
                let best = max(cloudLP.stars, localLP.stars)
                totalFromLessonsDelta += max(0, best - cloudLP.stars)
                mergedLessons[lessonId] = LessonProgress(
                    stars: best,
                    completedAt: min(cloudLP.completedAt, localLP.completedAt),
                    lastAttemptAt: max(cloudLP.lastAttemptAt, localLP.lastAttemptAt),
                    attemptCount: max(cloudLP.attemptCount, localLP.attemptCount)
                )
            } else {
                mergedLessons[lessonId] = localLP
                totalFromLessonsDelta += localLP.stars
            }
        }

        merged.lessonProgress = mergedLessons
        merged.totalStars = max(cloud.totalStars + totalFromLessonsDelta, local.totalStars)
        merged.currentStreak = max(cloud.currentStreak, local.currentStreak)
        merged.highestStreak = max(cloud.highestStreak, local.highestStreak, merged.currentStreak)
        if let localDate = local.lastActivityDate, let cloudDate = cloud.lastActivityDate {
            merged.lastActivityDate = max(localDate, cloudDate)
        } else {
            merged.lastActivityDate = cloud.lastActivityDate ?? local.lastActivityDate
        }

        var wordSet = Set(cloud.learnedWords.map { $0.lowercased() })
        var words = cloud.learnedWords
        for w in local.learnedWords where wordSet.insert(w.lowercased()).inserted {
            words.append(w)
        }
        merged.learnedWords = words
        return merged
    }
}
