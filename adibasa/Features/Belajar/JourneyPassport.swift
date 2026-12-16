import SwiftUI

struct JourneyPassport: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let course = appState.learningCourse
        let progress = appState.currentUser.progress
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    Text(course.title).font(AdibasaTheme.heading)
                    HStack(spacing: 20) {
                        Label("\(progress.currentStreak) hari", systemImage: "flame.fill")
                        Label("\(progress.totalStars) bintang", systemImage: "star.fill")
                    }
                    .font(.headline)
                    .foregroundStyle(AdibasaTheme.brandGreen)
                    Text("Selesaikan semua pelajaran dalam satu unit untuk mengumpulkan cap.")
                        .font(.subheadline)
                        .multilineTextAlignment(.center)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 144), spacing: 16)], spacing: 22) {
                        ForEach(Array(course.units.enumerated()), id: \.element.id) { index, unit in
                            let earned = course.isUnitFinished(at: index, progress: progress)
                            VStack(spacing: 7) {
                                Image(decorative: "Journey/" + unit.landscape.rawValue)
                                    .resizable().scaledToFit()
                                    .saturation(earned ? 1 : 0)
                                    .opacity(earned ? 1 : 0.48)
                                    .overlay(alignment: .topTrailing) {
                                        if earned {
                                            Image(systemName: "checkmark.seal.fill")
                                                .font(.title).foregroundStyle(AdibasaTheme.onAction, AdibasaTheme.brandGreen)
                                                .padding(5)
                                        }
                                    }
                                    .accessibilityHidden(true)
                                Text(unit.title).font(.headline).multilineTextAlignment(.center)
                                Text(earned ? "Unit \(index + 1) selesai" : "\(unit.finishedCount(progress))/\(unit.lessons.count) selesai")
                                    .font(.caption.bold())
                            }
                            .padding(9)
                            .accessibilityElement(children: .combine)
                            .background(AdibasaTheme.surfaceCard)
                            .overlay(Rectangle().strokeBorder(AdibasaTheme.brandBrown, style: StrokeStyle(lineWidth: 2, dash: [5, 4])))
                            .rotationEffect(.degrees(earned ? (index.isMultiple(of: 2) ? -3 : 3) : 0))
                        }
                    }
                }
                .foregroundStyle(AdibasaTheme.brandBrown)
                .padding(20)
            }
            .background(AdibasaTheme.surfaceCream.ignoresSafeArea())
            .navigationTitle("Paspor belajar")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Tutup") { dismiss() }
                }
            }
            .task { await appState.loadCourseIfNeeded() }
        }
    }
}
