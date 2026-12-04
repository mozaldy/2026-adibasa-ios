import SwiftUI

struct LessonSelectionView: View {
    @Environment(AppState.self) private var appState

    let section: LearningSection
    let unit: LearningUnit
    let isOffline: Bool

    @State private var lessons: [Lesson] = []
    @State private var isLoading = true
    @State private var activeLesson: Lesson?

    var body: some View {
        ZStack {
            AdibasaTheme.surfaceCream.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 14) {
                    if isLoading && lessons.isEmpty {
                        ProgressView("Memuat pelajaran...")
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 50)
                    } else if lessons.isEmpty {
                        AdibasaCard {
                            Text("Belum ada pelajaran pada unit ini.")
                                .font(AdibasaTheme.bodyMedium(15))
                                .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.7))
                                .frame(maxWidth: .infinity)
                        }
                    } else {
                        ForEach(Array(lessons.enumerated()), id: \.element.id) { index, lesson in
                            let progress = appState.currentUser.progress.lessonProgress[lesson.id]
                            let isUnlocked = index == 0 || appState.currentUser.progress.lessonProgress[lessons[index - 1].id] != nil

                            LessonNodeCard(
                                lesson: lesson,
                                stars: progress?.stars ?? 0,
                                attemptCount: progress?.attemptCount ?? 0,
                                isUnlocked: isUnlocked
                            ) {
                                Haptics.medium()
                                activeLesson = lesson
                            }
                        }
                    }
                }
                .padding(16)
            }
        }
        .navigationTitle(unit.title)
        .navigationBarTitleDisplayMode(.large)
        .fullScreenCover(item: $activeLesson) { lesson in
            ChallengeRunnerView(lesson: lesson)
        }
        .task {
            if lessons.isEmpty {
                await loadLessons()
            }
        }
    }

    private func loadLessons() async {
        isLoading = true
        defer { isLoading = false }
        if isOffline {
            lessons = OfflineStarterCurriculum.lessons(for: unit.id)
            return
        }
        do {
            let remote = try await appState.firestoreService.loadLessons(
                sectionId: section.id,
                sectionOrder: section.order,
                unitId: unit.id,
                unitOrder: unit.order
            )
            lessons = remote.isEmpty ? OfflineStarterCurriculum.lessons(for: unit.id) : remote
        } catch {
            lessons = OfflineStarterCurriculum.lessons(for: unit.id)
        }
    }
}

private struct LessonNodeCard: View {
    let lesson: Lesson
    let stars: Int
    let attemptCount: Int
    let isUnlocked: Bool
    let onStart: () -> Void

    var body: some View {
        Button(action: onStart) {
            AdibasaCard(padding: 16) {
                HStack(spacing: 14) {
                    ZStack {
                        Circle()
                            .fill(isUnlocked ? AdibasaTheme.brandGreen.opacity(0.16) : AdibasaTheme.outlineTan.opacity(0.2))
                            .frame(width: 52, height: 52)
                        Image(systemName: stars > 0 ? "checkmark.seal.fill" : (isUnlocked ? "play.fill" : "lock.fill"))
                            .font(.title3)
                            .foregroundStyle(isUnlocked ? AdibasaTheme.brandGreen : AdibasaTheme.brandBrown.opacity(0.4))
                    }

                    VStack(alignment: .leading, spacing: 5) {
                        Text("Pelajaran \(lesson.order)")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(AdibasaTheme.brandGreenDark)
                        Text(lesson.title)
                            .font(AdibasaTheme.subheading(17))
                            .foregroundStyle(AdibasaTheme.brandBrown)
                        Text("\(lesson.challenges.count) tantangan")
                            .font(.caption)
                            .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.65))
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 6) {
                        HStack(spacing: 3) {
                            ForEach(1...3, id: \.self) { i in
                                Image(systemName: i <= stars ? "star.fill" : "star")
                                    .font(.system(size: 14))
                                    .foregroundStyle(i <= stars ? AdibasaTheme.gold : AdibasaTheme.outlineTan)
                            }
                        }

                        if attemptCount > 0 {
                            Text("Ulangi")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(AdibasaTheme.brandGreenDark)
                        } else if isUnlocked {
                            Text("Mulai")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(AdibasaTheme.brandGreen)
                        }
                    }
                }
            }
            .opacity(isUnlocked ? 1.0 : 0.62)
        }
        .buttonStyle(.plain)
        .disabled(!isUnlocked || lesson.challenges.isEmpty)
    }
}
