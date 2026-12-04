import SwiftUI

struct BelajarTabView: View {
    @Environment(AppState.self) private var appState

    @State private var sections: [LearningSection] = []
    @State private var isLoading = true
    @State private var isUsingOfflineFallback = false

    var body: some View {
        NavigationStack {
            ZStack {
                AdibasaTheme.surfaceCream.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        progressSummaryHeader

                        if isUsingOfflineFallback {
                            HStack(spacing: 8) {
                                Image(systemName: "icloud.slash")
                                    .font(.caption.weight(.semibold))
                                Text("Mode kurikulum offline aktif. Progresmu tetep kesimpen lokal.")
                                    .font(.caption)
                                Spacer()
                                Button("Muat Ulang") {
                                    Task { await loadSections() }
                                }
                                .font(.caption.weight(.bold))
                            }
                            .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.8))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .background(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(AdibasaTheme.surfaceCard)
                            )
                        }

                        if isLoading && sections.isEmpty {
                            VStack(spacing: 12) {
                                ProgressView()
                                Text("Memuat peta belajar...")
                                    .font(AdibasaTheme.caption(14))
                                    .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.65))
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 60)
                        } else {
                            ForEach(sections) { section in
                                NavigationLink(value: section) {
                                    SectionMapCard(section: section)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(16)
                }
                .refreshable {
                    await loadSections()
                }
            }
            .navigationTitle("Belajar")
            .navigationBarTitleDisplayMode(.large)
            .navigationDestination(for: LearningSection.self) { section in
                UnitSelectionView(section: section, isOffline: isUsingOfflineFallback)
            }
            .task {
                if sections.isEmpty {
                    await loadSections()
                }
            }
        }
    }

    private var progressSummaryHeader: some View {
        let progress = appState.currentUser.progress

        return AdibasaCard(padding: 16) {
            HStack(spacing: 14) {
                Image(appState.currentUser.personaCharacter.assetName)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 56, height: 56)
                    .padding(4)
                    .background(
                        Circle().fill(AdibasaTheme.surfaceCream)
                    )

                VStack(alignment: .leading, spacing: 4) {
                    Text("Sugeng sinau, \(appState.currentUser.displayName)!")
                        .font(AdibasaTheme.heading(18))
                        .foregroundStyle(AdibasaTheme.brandBrown)
                    Text("\(progress.lessonProgress.count) pelajaran rampung • \(progress.learnedWords.count) kosakata")
                        .font(AdibasaTheme.caption(13))
                        .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.7))
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 6) {
                    HStack(spacing: 4) {
                        Image(systemName: "flame.fill")
                            .foregroundStyle(.orange)
                        Text("\(progress.currentStreak)")
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .foregroundStyle(AdibasaTheme.brandBrown)
                    }
                    HStack(spacing: 4) {
                        Image(systemName: "star.fill")
                            .foregroundStyle(AdibasaTheme.gold)
                        Text("\(progress.totalStars)")
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .foregroundStyle(AdibasaTheme.brandBrown)
                    }
                }
            }
        }
    }

    private func loadSections() async {
        isLoading = true
        defer { isLoading = false }
        do {
            let remote = try await appState.firestoreService.loadSections()
            if !remote.isEmpty {
                sections = remote
                isUsingOfflineFallback = false
            } else {
                sections = OfflineStarterCurriculum.sections
                isUsingOfflineFallback = true
            }
        } catch {
            sections = OfflineStarterCurriculum.sections
            isUsingOfflineFallback = true
        }
    }
}

private struct SectionMapCard: View {
    let section: LearningSection

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .bottomLeading) {
                Image(section.mapAssetName)
                    .resizable()
                    .scaledToFill()
                    .frame(height: 150)
                    .clipped()

                LinearGradient(
                    colors: [.clear, .black.opacity(0.65)],
                    startPoint: .top,
                    endPoint: .bottom
                )

                VStack(alignment: .leading, spacing: 4) {
                    Text("BAGIAN \(section.order)")
                        .font(.system(size: 11, weight: .heavy, design: .rounded))
                        .tracking(1.0)
                        .foregroundStyle(.white.opacity(0.9))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(AdibasaTheme.brandGreen))

                    Text(section.title)
                        .font(AdibasaTheme.displayTitle(22))
                        .foregroundStyle(.white)
                }
                .padding(16)
            }

            HStack {
                Text(section.description.isEmpty ? "Jelajahi unit dan tantangan bahasa Jawa" : section.description)
                    .font(AdibasaTheme.bodyMedium(14))
                    .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.85))
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                Spacer()
                Image(systemName: "chevron.right.circle.fill")
                    .font(.title2)
                    .foregroundStyle(AdibasaTheme.brandGreen)
            }
            .padding(16)
            .background(AdibasaTheme.surfaceCard)
        }
        .clipShape(RoundedRectangle(cornerRadius: AdibasaTheme.cardRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: AdibasaTheme.cardRadius, style: .continuous)
                .strokeBorder(AdibasaTheme.outlineTan.opacity(0.35), lineWidth: 1)
        )
    }
}
