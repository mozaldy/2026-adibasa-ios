import SwiftUI

struct BelajarTabView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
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
            Group {
                if typeSize >= .xxLarge {
                    ScrollView {
                        LazyVStack(spacing: 12) {
                            ForEach(Array(course.units.enumerated()), id: \.element.id) { index, unit in
                                Button {
                                    destination = unit
                                } label: {
                                    AdibasaCard {
                                        VStack(alignment: .leading, spacing: 8) {
                                            Text("Unit \(index + 1) · \(unit.landscape.title)")
                                                .font(.subheadline)
                                            Text(unit.title).font(AdibasaTheme.heading)
                                            Text("\(unit.finishedCount(appState.currentUser.progress)) dari \(unit.lessons.count) selesai")
                                            if index == course.currentUnit(appState.currentUser.progress) && !course.isUnitFinished(at: index, progress: appState.currentUser.progress) {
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
                        moving: moving && destination == nil && !showPassport,
                        zoom: zoom,
                        destination: $destination,
                        progressIndex: $progressIndex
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
        }
        .task {
            await appState.loadCourseIfNeeded()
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
