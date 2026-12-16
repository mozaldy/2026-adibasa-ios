import SwiftUI

struct BelajarTabView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("journey.paused") private var paused = false
    @State private var destination: JourneyUnit?
    @State private var lockedPreview: LockedUnitPreview?
    @State private var quickRetryLesson: Lesson?
    @State private var quickRetryUnit: JourneyUnit?
    @State private var progressIndex: Int?
    @State private var showPassport = false
    @Namespace private var zoom

    struct LockedUnitPreview: Identifiable {
        let id: String
        let unit: JourneyUnit
        let number: Int
        let decision: UnitAccessDecision
        let prerequisiteUnit: JourneyUnit?
    }

    private var course: LearningCourse { appState.learningCourse }
    private var moving: Bool {
        !paused && !reduceMotion && scenePhase == .active && appState.selectedTab == .belajar
    }

    var body: some View {
        NavigationStack {
            Group {
                if typeSize >= .xxLarge {
                    ScrollView {
                        LazyVStack(spacing: 12) {
                            ForEach(Array(course.units.enumerated()), id: \.element.id) { index, unit in
                                let decision = course.accessDecision(forUnitAt: index, progress: appState.currentUser.progress)
                                Button {
                                    openUnit(unit, at: index, decision: decision)
                                } label: {
                                    AdibasaCard {
                                        VStack(alignment: .leading, spacing: 8) {
                                            HStack {
                                                Text("Unit \(index + 1) · \(unit.guideDisplayName.map { "Bersama \($0)" } ?? unit.landscape.title)")
                                                    .font(.subheadline)
                                                Spacer()
                                                if !decision.isUnlocked {
                                                    Image(systemName: "lock.fill")
                                                } else if decision.isCompleted {
                                                    Image(systemName: "checkmark.seal.fill")
                                                        .foregroundStyle(AdibasaTheme.brandGreenDark)
                                                }
                                            }
                                            Text(unit.title).font(AdibasaTheme.heading)
                                            if !unit.communicativeGoal.isEmpty {
                                                Text(unit.communicativeGoal)
                                                    .font(.subheadline)
                                                    .foregroundStyle(AdibasaTheme.secondaryInk)
                                            }
                                            if decision.hasCompatibleCatalog {
                                                Text("\(decision.masteredCount) dari \(decision.totalRequiredCount) kata dikuasai")
                                                    .font(.subheadline.weight(.semibold))
                                            } else {
                                                Text("\(unit.finishedCount(appState.currentUser.progress)) dari \(unit.lessons.count) selesai")
                                            }
                                            if let lockReason = decision.lockReason {
                                                Label(lockReason, systemImage: "lock.fill")
                                                    .font(.caption.weight(.semibold))
                                                    .foregroundStyle(AdibasaTheme.secondaryInk)
                                            } else if index == course.currentUnit(appState.currentUser.progress) && !decision.isCompleted {
                                                Label("Lanjut di sini", systemImage: "tram.fill")
                                                    .foregroundStyle(AdibasaTheme.brandGreenDark)
                                            }
                                        }
                                        .multilineTextAlignment(.leading)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                    }
                                }
                                .buttonStyle(.plain)
                                .matchedTransitionSource(id: unit.id, in: zoom)
                                .accessibilityIdentifier("journey.unit.\(index + 1)")
                            }
                        }
                        .padding(16)
                    }
                } else {
                    UnitSelectionView(
                        course: course,
                        progress: appState.currentUser.progress,
                        moving: moving && destination == nil && !showPassport && lockedPreview == nil,
                        zoom: zoom,
                        destination: $destination,
                        progressIndex: $progressIndex,
                        onSelectLockedUnit: { unit, index, decision in
                            lockedPreview = LockedUnitPreview(
                                id: unit.id,
                                unit: unit,
                                number: index + 1,
                                decision: decision,
                                prerequisiteUnit: index > 0 ? course.units[index - 1] : nil
                            )
                        }
                    )
                }
            }
            .background(AdibasaTheme.surfaceCream.ignoresSafeArea())
            .toolbarBackground(AdibasaTheme.surfaceCream, for: .navigationBar, .tabBar)
            .toolbarBackground(.visible, for: .navigationBar, .tabBar)
            .navigationTitle(course.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Paspor belajar", systemImage: "book.closed.fill") { showPassport = true }
                }
                ToolbarItem(placement: .topBarTrailing) { settingsMenu }
            }
            .navigationDestination(item: $destination) { unit in
                LessonSelectionView(
                    unit: unit,
                    number: (course.units.firstIndex { $0.id == unit.id } ?? 0) + 1,
                    moving: moving
                )
                .navigationTransition(.zoom(sourceID: unit.id, in: zoom))
            }
            .sheet(isPresented: $showPassport) {
                JourneyPassport()
            }
            .sheet(item: $lockedPreview) { preview in
                LockedUnitPreviewSheet(
                    preview: preview,
                    progress: appState.currentUser.progress,
                    course: course,
                    onPracticeRemaining: { unit, retryLesson in
                        lockedPreview = nil
                        quickRetryUnit = unit
                        quickRetryLesson = retryLesson
                    },
                    onOpenPrerequisite: { unit in
                        lockedPreview = nil
                        destination = unit
                    }
                )
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
            }
            .fullScreenCover(item: $quickRetryLesson) { lesson in
                ChallengeRunnerView(
                    lesson: lesson,
                    unit: quickRetryUnit,
                    practiceOnly: true,
                    evidenceSource: .focusedRetry
                )
            }
        }
        .task {
            await appState.loadCourseIfNeeded()
        }
    }

    private func openUnit(_ unit: JourneyUnit, at index: Int, decision: UnitAccessDecision) {
        if decision.isUnlocked {
            destination = unit
        } else {
            lockedPreview = LockedUnitPreview(
                id: unit.id,
                unit: unit,
                number: index + 1,
                decision: decision,
                prerequisiteUnit: index > 0 ? course.units[index - 1] : nil
            )
        }
    }

    private var settingsMenu: some View {
        Menu {
            if !reduceMotion {
                Button(paused ? "Putar animasi" : "Jeda animasi",
                       systemImage: paused ? "play.fill" : "pause.fill") {
                    paused.toggle()
                }
            }
            Button("Muat ulang kursus", systemImage: "arrow.clockwise") {
                Task { await appState.loadCourseIfNeeded(refresh: true) }
            }
            .disabled(appState.loadingCourse)
        } label: {
            Image(systemName: appState.loadingCourse ? "arrow.triangle.2.circlepath" : "ellipsis.circle")
        }
        .accessibilityLabel("Pengaturan peta dan kursus")
    }
}

private struct LockedUnitPreviewSheet: View {
    @Environment(\.dismiss) private var dismiss
    let preview: BelajarTabView.LockedUnitPreview
    let progress: UserProgress
    let course: LearningCourse
    let onPracticeRemaining: (JourneyUnit, Lesson) -> Void
    let onOpenPrerequisite: (JourneyUnit) -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    AdibasaCard(padding: 16) {
                        VStack(alignment: .leading, spacing: 8) {
                            Label("Unit \(preview.number) · Terkunci", systemImage: "lock.fill")
                                .font(.subheadline.bold())
                                .foregroundStyle(AdibasaTheme.secondaryInk)
                            Text(preview.unit.title)
                                .font(AdibasaTheme.displayTitle)
                                .foregroundStyle(AdibasaTheme.brandBrown)
                            if let guide = preview.unit.guideDisplayName {
                                Text("Pemandu: \(guide)")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(AdibasaTheme.brandGreenDark)
                            }
                            if !preview.unit.communicativeGoal.isEmpty {
                                Text(preview.unit.communicativeGoal)
                                    .font(.body)
                                    .foregroundStyle(AdibasaTheme.secondaryInk)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    if let reason = preview.decision.lockReason {
                        AdibasaCard(padding: 16) {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("Syarat membuka unit ini")
                                    .font(AdibasaTheme.subheading)
                                    .foregroundStyle(AdibasaTheme.brandBrown)
                                Text(reason)
                                    .font(.body)
                                    .foregroundStyle(AdibasaTheme.secondaryInk)

                                if let prereq = preview.prerequisiteUnit {
                                    let remaining = prereq.remainingSenseIds(progress)
                                    if !remaining.isEmpty {
                                        let words = remaining.prefix(6).compactMap { VocabularyCatalog.sense(for: $0)?.form }
                                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 110))], alignment: .leading, spacing: 8) {
                                            ForEach(words, id: \.self) { w in
                                                AdibasaTagPill(text: w, icon: "circle")
                                            }
                                        }
                                        if let retry = course.focusedRetryLesson(for: prereq, progress: progress) {
                                            Button(retry.title) {
                                                onPracticeRemaining(prereq, retry)
                                            }
                                            .buttonStyle(AdibasaPrimaryButtonStyle())
                                        }
                                        Button("Buka \(prereq.title)") {
                                            onOpenPrerequisite(prereq)
                                        }
                                        .buttonStyle(AdibasaSecondaryButtonStyle())
                                    }
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
                .padding(16)
            }
            .background(AdibasaTheme.surfaceCream.ignoresSafeArea())
            .navigationTitle("Pratinjau unit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Tutup") { dismiss() }
                }
            }
        }
    }
}
