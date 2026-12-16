import SwiftUI

struct KamusTabView: View {
    private enum Scope { case learned, dictionary }

    @Environment(AppState.self) private var appState
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var scope = Scope.learned
    @State private var searchText = ""
    @State private var selectedFilter: DictionaryFilter = .all
    @State private var selectedEntry: DictionaryEntry?
    @State private var practiceAfterDismiss: DictionaryEntry?
    @State private var activeReviewLesson: Lesson?

    private var store: DictionaryStore { appState.dictionaryStore }
    private var progress: UserProgress { appState.currentUser.progress }
    private var query: String { searchText.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        let learned = store.learnedEntries(for: progress)
        let entries = store.filteredEntries(query: query, filter: selectedFilter,
                                            in: scope == .learned ? learned : nil)
        let dueSenseIds = progress.dueReviewSenseIds()
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    if scope == .dictionary && !store.isLoaded {
                        ContentUnavailableView("Kamus belum tersedia", systemImage: "book.closed",
                                               description: Text("Coba buka kembali Adibasa."))
                    } else if scope == .learned && learned.isEmpty && query.isEmpty {
                        firstLesson
                    } else {
                        if scope == .learned && query.isEmpty && selectedFilter == .all && !dueSenseIds.isEmpty {
                            dueReviewCard(senseIds: dueSenseIds)
                        }
                        resultsHeader(count: entries.count)
                        if entries.isEmpty {
                            emptyResults
                        } else if scope == .learned && query.isEmpty {
                            let groups = VocabularyGroup.sections(entries: entries, progress: progress,
                                                                  course: appState.learningCourse)
                            ForEach(groups) { group in
                                if let title = group.title {
                                    Text(title)
                                        .font(.subheadline.bold())
                                        .foregroundStyle(AdibasaTheme.brandGreenDark)
                                        .accessibilityAddTraits(.isHeader)
                                        .padding(.top, 4)
                                }
                                AdibasaCard(padding: 14) {
                                    VStack(spacing: 10) {
                                        ForEach(group.entries) { entry in
                                            if entry.id != group.entries.first?.id { Divider() }
                                            wordRow(entry)
                                        }
                                    }
                                }
                            }
                        } else {
                            if scope == .dictionary && query.isEmpty && selectedFilter == .all,
                               let word = store.wordOfTheDay() {
                                dailyWord(word)
                            }
                            ForEach(entries) { entry in
                                wordRow(entry)
                                Divider()
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
            }
            .id(scope)
            .safeAreaInset(edge: .top, spacing: 0) {
                Picker("Daftar kata", selection: $scope) {
                    Text("Dipelajari").tag(Scope.learned)
                    Text("Semua kata").tag(Scope.dictionary)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(AdibasaTheme.surfaceCream, ignoresSafeAreaEdges: [])
            }
            .background(AdibasaTheme.surfaceCream)
            .navigationTitle("Kamus")
            .searchable(text: $searchText, prompt: "Cari kata Jawa atau Indonesia")
            .onChange(of: scope) { selectedFilter = .all }
            .task {
                if !learned.isEmpty { await appState.loadCourseIfNeeded() }
            }
            .sheet(item: $selectedEntry, onDismiss: {
                guard let chosen = practiceAfterDismiss else { return }
                practiceAfterDismiss = nil
                appState.practiceWordInNgobrol(chosen)
            }) { entry in
                WordDetailSheet(entry: entry) { chosen in
                    practiceAfterDismiss = chosen
                    selectedEntry = nil
                }
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
            }
            .fullScreenCover(item: $activeReviewLesson) { review in
                ChallengeRunnerView(
                    lesson: review,
                    practiceOnly: true,
                    evidenceSource: .spacedReview
                )
            }
        }
    }

    private func dueReviewCard(senseIds: [String]) -> some View {
        let preview = senseIds.prefix(4).compactMap { VocabularyCatalog.sense(for: $0)?.form }
        return AdibasaCard(padding: 14) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label("Perlu diulang", systemImage: "arrow.clockwise.circle.fill")
                        .font(.subheadline.bold())
                        .foregroundStyle(AdibasaTheme.brandGreenDark)
                    Spacer()
                    Text("\(senseIds.count) kata")
                        .font(.caption.bold().monospacedDigit())
                        .foregroundStyle(AdibasaTheme.secondaryInk)
                }
                if !preview.isEmpty {
                    Text(preview.joined(separator: " · ") + (senseIds.count > 4 ? " · +\(senseIds.count - 4) lagi" : ""))
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(AdibasaTheme.brandBrown)
                }
                if let reviewLesson = appState.learningCourse.spacedReviewLesson(for: progress) {
                    Button("Mulai ulasan singkat") {
                        Haptics.light()
                        activeReviewLesson = reviewLesson
                    }
                    .buttonStyle(AdibasaPrimaryButtonStyle())
                    .accessibilityIdentifier("kamus.startReview")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func resultsHeader(count: Int) -> some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
        return layout {
            Group {
                if !query.isEmpty || selectedFilter != .all {
                    Text("\(count) hasil")
                } else if scope == .learned {
                    Text("\(count) kata dipelajari")
                } else {
                    Text("\(count) kata")
                }
            }
            .font(.subheadline)
            .foregroundStyle(AdibasaTheme.secondaryInk)
            if !typeSize.isAccessibilitySize { Spacer() }
            Menu {
                Picker("Filter", selection: $selectedFilter) {
                    ForEach(DictionaryFilter.allCases) { filter in
                        Label(filter.rawValue, systemImage: filter.icon).tag(filter)
                    }
                }
            } label: {
                Label(selectedFilter == .all ? "Filter" : selectedFilter.rawValue,
                      systemImage: selectedFilter == .all ? "line.3.horizontal.decrease" : selectedFilter.icon)
                    .font(.subheadline.bold())
                    .frame(minHeight: 44)
            }
        }
    }

    private var firstLesson: some View {
        ContentUnavailableView {
            Label("Belum ada kata yang dipelajari", systemImage: "book.closed")
        } description: {
            Text("Setiap kali kamu menyelesaikan pelajaran, kata baru akan muncul di sini.")
        } actions: {
            Button("Buka Belajar") { appState.selectedTab = .belajar }
                .buttonStyle(AdibasaPrimaryButtonStyle())
        }
        .padding(.top, 32)
    }

    private var emptyResults: some View {
        VStack(spacing: 12) {
            if selectedFilter == .bookmarked && query.isEmpty {
                Label("Belum ada kata tersimpan di sini", systemImage: "bookmark")
                Text("Ketuk penanda di samping kata untuk menyimpannya.")
                    .font(.body)
            } else {
                Text(query.isEmpty ? "Belum ada hasil" : "Tidak ada hasil untuk “\(query)”")
            }
            if selectedFilter != .all {
                Button("Hapus filter") { selectedFilter = .all }
                    .buttonStyle(AdibasaSecondaryButtonStyle())
            } else if scope == .learned {
                Button("Cari di semua kata") { scope = .dictionary }
                    .buttonStyle(AdibasaSecondaryButtonStyle())
            }
        }
        .font(.headline)
        .foregroundStyle(AdibasaTheme.brandBrown)
        .multilineTextAlignment(.center)
        .padding(.vertical, 24)
        .frame(maxWidth: .infinity)
    }

    private func dailyWord(_ word: DictionaryEntry) -> some View {
        AdibasaCard {
            VStack(alignment: .leading, spacing: 8) {
                Label("Kata hari ini", systemImage: "sun.max.fill")
                    .font(.subheadline.bold())
                    .foregroundStyle(AdibasaTheme.brandGreenDark)
                wordRow(word, featured: true)
                if !word.exampleSentence.isEmpty {
                    Text("“\(word.exampleSentence)”")
                        .font(.system(.body, design: .serif).italic())
                        .foregroundStyle(AdibasaTheme.secondaryInk)
                }
            }
        }
    }

    private func wordRow(_ entry: DictionaryEntry, featured: Bool = false) -> some View {
        HStack(alignment: .center, spacing: 8) {
            Button {
                selectedEntry = entry
            } label: {
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 6) {
                        Text(entry.word)
                            .font(featured ? AdibasaTheme.displayTitle : AdibasaTheme.word)
                        if scope == .learned, let sense = store.resolvedSense(for: entry) {
                            let record = progress.masteryRecord(for: sense.id)
                            if record.isIntroduced {
                                Text(record.status.badgeText)
                                    .font(.caption2.bold())
                                    .foregroundStyle(record.isMastered ? AdibasaTheme.successText : AdibasaTheme.brandGreenDark)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 3)
                                    .background(
                                        (record.isMastered ? AdibasaTheme.successBackground : AdibasaTheme.brandGreen.opacity(0.14)),
                                        in: Capsule()
                                    )
                            }
                        }
                    }
                    let count = store.meanings(of: entry).count
                    if scope == .dictionary {
                        Text(count > 1 ? "\(entry.registerBadge) · \(count) arti" : entry.registerBadge)
                            .font(.caption.bold())
                            .foregroundStyle(AdibasaTheme.brandGreenDark)
                    }
                    Text(entry.definition.isEmpty ? "Arti belum tersedia" : entry.definition)
                        .font(.body)
                        .foregroundStyle(scope == .learned ? AdibasaTheme.secondaryInk : AdibasaTheme.brandBrown)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                }
                .multilineTextAlignment(.leading)
                .foregroundStyle(AdibasaTheme.brandBrown)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            BookmarkButton(entry: entry)
        }
    }
}
