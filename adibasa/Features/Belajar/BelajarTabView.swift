import SwiftUI

struct BelajarTabView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("journey.paused") private var paused = false
    @State private var destination: JourneyUnit?
    @State private var progressIndex: Int?
    @State private var showPassport = false
    @Namespace private var zoom

    private var course: LearningCourse { appState.learningCourse }
    private var moving: Bool {
        !paused && !reduceMotion && scenePhase == .active && appState.selectedTab == .belajar
    }

    var body: some View {
        NavigationStack {
            UnitSelectionView(
                course: course,
                progress: appState.currentUser.progress,
                moving: moving && destination == nil && !showPassport,
                zoom: zoom,
                destination: $destination,
                progressIndex: $progressIndex
            )
            .safeAreaInset(edge: .top, spacing: 0) {
                header
            }
            .background(JourneyPalette.ink.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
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
        }
        .task {
            await appState.loadCourseIfNeeded()
        }
    }

    private var header: some View {
        HStack(spacing: 8) {
            Button { showPassport = true } label: {
                Image(systemName: "book.closed.fill")
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("Paspor belajar")
            Spacer(minLength: 0)
            Text(course.title)
                .font(AdibasaTheme.displayTitle(23))
                .lineLimit(1)
                .minimumScaleFactor(0.72)
                .foregroundStyle(JourneyPalette.paper)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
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
                Text(course.isOffline ? "Kurikulum offline" : "Kurikulum online")
            } label: {
                Image(systemName: appState.loadingCourse ? "arrow.triangle.2.circlepath" : "ellipsis.circle")
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("Pengaturan peta dan kursus")
        }
        .font(.system(size: 19, weight: .semibold))
        .foregroundStyle(JourneyPalette.amber)
        .padding(.horizontal, 9)
        .padding(.vertical, 3)
        .background(JourneyPalette.ink)
        .overlay(alignment: .bottom) { JourneyPalette.amber.frame(height: 2) }
    }
}
