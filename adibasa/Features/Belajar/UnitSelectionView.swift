import SwiftUI

struct UnitSelectionView: View {
    @Environment(AppState.self) private var appState

    let section: LearningSection
    let isOffline: Bool

    @State private var units: [LearningUnit] = []
    @State private var isLoading = true

    var body: some View {
        ZStack {
            AdibasaTheme.surfaceCream.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if !section.description.isEmpty {
                        Text(section.description)
                            .font(AdibasaTheme.bodyMedium(15))
                            .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.8))
                            .padding(.horizontal, 4)
                    }

                    if isLoading && units.isEmpty {
                        ProgressView("Memuat unit...")
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 50)
                    } else if units.isEmpty {
                        AdibasaCard {
                            Text("Belum ada unit tersedia untuk bagian ini.")
                                .font(AdibasaTheme.bodyMedium(15))
                                .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.7))
                                .frame(maxWidth: .infinity)
                        }
                    } else {
                        ForEach(units) { unit in
                            NavigationLink(value: UnitRoute(section: section, unit: unit, isOffline: isOffline)) {
                                UnitCard(unit: unit)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(16)
            }
        }
        .navigationTitle(section.title)
        .navigationBarTitleDisplayMode(.large)
        .navigationDestination(for: UnitRoute.self) { route in
            LessonSelectionView(section: route.section, unit: route.unit, isOffline: route.isOffline)
        }
        .task {
            if units.isEmpty {
                await loadUnits()
            }
        }
    }

    private func loadUnits() async {
        isLoading = true
        defer { isLoading = false }
        if isOffline {
            units = OfflineStarterCurriculum.units(for: section.id)
            return
        }
        do {
            let remote = try await appState.firestoreService.loadUnits(sectionId: section.id)
            units = remote.isEmpty ? OfflineStarterCurriculum.units(for: section.id) : remote
        } catch {
            units = OfflineStarterCurriculum.units(for: section.id)
        }
    }
}

struct UnitRoute: Hashable {
    let section: LearningSection
    let unit: LearningUnit
    let isOffline: Bool
}

private struct UnitCard: View {
    let unit: LearningUnit

    var body: some View {
        AdibasaCard(padding: 16) {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(AdibasaTheme.brandGreen.gradient)
                        .frame(width: 48, height: 48)
                    Text("\(unit.order)")
                        .font(.system(size: 20, weight: .bold, design: .serif))
                        .foregroundStyle(.white)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("Unit \(unit.order)")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(AdibasaTheme.brandGreenDark)
                    Text(unit.title)
                        .font(AdibasaTheme.subheading(17))
                        .foregroundStyle(AdibasaTheme.brandBrown)
                    if !unit.description.isEmpty {
                        Text(unit.description)
                            .font(AdibasaTheme.caption(13))
                            .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.72))
                            .lineLimit(2)
                    }
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.45))
            }
        }
    }
}
