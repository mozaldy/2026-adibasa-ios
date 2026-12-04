import SwiftUI

struct KamusTabView: View {
    @Environment(AppState.self) private var appState

    @State private var searchText = ""
    @State private var selectedFilter: DictionaryFilter = .all
    @State private var selectedEntry: DictionaryEntry?

    private var filteredEntries: [DictionaryEntry] {
        appState.dictionaryStore.filteredEntries(query: searchText, filter: selectedFilter)
    }

    private var wordOfTheDay: DictionaryEntry? {
        appState.dictionaryStore.wordOfTheDay()
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AdibasaTheme.surfaceCream.ignoresSafeArea()

                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 14) {
                        if searchText.isEmpty && selectedFilter == .all, let wotd = wordOfTheDay {
                            wordOfTheDayCard(wotd)
                        }

                        // Filter chips
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(DictionaryFilter.allCases) { filter in
                                    let isSelected = selectedFilter == filter
                                    Button {
                                        Haptics.light()
                                        selectedFilter = filter
                                    } label: {
                                        HStack(spacing: 5) {
                                            Image(systemName: filter.icon)
                                                .font(.system(size: 11.5, weight: .semibold))
                                            Text(filter.rawValue)
                                                .font(AdibasaTheme.label(13))
                                        }
                                        .foregroundStyle(isSelected ? .white : AdibasaTheme.brandBrown)
                                        .padding(.horizontal, 13)
                                        .padding(.vertical, 8)
                                        .background(
                                            Capsule(style: .continuous)
                                                .fill(isSelected ? AdibasaTheme.brandGreen : AdibasaTheme.surfaceCard)
                                        )
                                        .overlay(
                                            Capsule(style: .continuous)
                                                .strokeBorder(AdibasaTheme.outlineTan.opacity(isSelected ? 0 : 0.4), lineWidth: 1)
                                        )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.vertical, 2)
                        }

                        // Result count
                        Text("\(filteredEntries.count) entri kamus")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.6))
                            .padding(.horizontal, 4)

                        if filteredEntries.isEmpty {
                            AdibasaCard(padding: 24) {
                                VStack(spacing: 8) {
                                    Image(systemName: selectedFilter == .bookmarked ? "bookmark" : "magnifyingglass")
                                        .font(.title2)
                                        .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.45))
                                    Text(selectedFilter == .bookmarked
                                         ? "Belum ada kata tersimpan. Ketuk ikon bookmark kanggo nyimpen kosakata favoritmu."
                                         : "Ora nemu kata sing cocog karo \"\(searchText)\".")
                                        .font(AdibasaTheme.bodyMedium(14))
                                        .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.7))
                                        .multilineTextAlignment(.center)
                                }
                                .frame(maxWidth: .infinity)
                            }
                        } else {
                            ForEach(filteredEntries) { entry in
                                DictionaryRowCard(
                                    entry: entry,
                                    isBookmarked: appState.dictionaryStore.isBookmarked(entry),
                                    onTap: {
                                        Haptics.light()
                                        selectedEntry = entry
                                    },
                                    onToggleBookmark: {
                                        Haptics.light()
                                        appState.dictionaryStore.toggleBookmark(entry)
                                    }
                                )
                            }
                        }
                    }
                    .padding(16)
                }
            }
            .navigationTitle("Kamus")
            .navigationBarTitleDisplayMode(.large)
            .searchable(text: $searchText, prompt: "Cari kata Jawa utawa Indonesia...")
            .sheet(item: $selectedEntry) { entry in
                WordDetailSheet(entry: entry) { chosen in
                    selectedEntry = nil
                    appState.practiceWordInNgobrol(chosen)
                }
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
            }
        }
    }

    private func wordOfTheDayCard(_ entry: DictionaryEntry) -> some View {
        let bookmarked = appState.dictionaryStore.isBookmarked(entry)

        return AdibasaCard(padding: 18) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    AdibasaTagPill(text: "Tembung Dino Iki", icon: "sun.max.fill", tint: AdibasaTheme.gold)
                    AdibasaTagPill(
                        text: entry.registerBadge,
                        tint: entry.isKrama ? AdibasaTheme.bronze : AdibasaTheme.brandGreen
                    )
                    Spacer()
                    Button {
                        Haptics.light()
                        appState.dictionaryStore.toggleBookmark(entry)
                    } label: {
                        Image(systemName: bookmarked ? "bookmark.fill" : "bookmark")
                            .foregroundStyle(bookmarked ? AdibasaTheme.gold : AdibasaTheme.brandBrown.opacity(0.55))
                    }
                    .buttonStyle(.plain)
                }

                Text(entry.word)
                    .font(AdibasaTheme.displayTitle(28))
                    .foregroundStyle(AdibasaTheme.brandBrown)

                Text(entry.definition)
                    .font(AdibasaTheme.bodyMedium(16))
                    .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.9))

                if !entry.exampleSentence.isEmpty {
                    Text("“\(entry.exampleSentence)”")
                        .font(.system(size: 14, weight: .regular, design: .serif).italic())
                        .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.75))
                }

                Button {
                    appState.practiceWordInNgobrol(entry)
                } label: {
                    Label("Latih di Ngobrol", systemImage: "bubble.left.and.text.bubble.right.fill")
                }
                .buttonStyle(AdibasaPrimaryButtonStyle())
                .padding(.top, 4)
            }
        }
    }
}

private struct DictionaryRowCard: View {
    let entry: DictionaryEntry
    let isBookmarked: Bool
    let onTap: () -> Void
    let onToggleBookmark: () -> Void

    var body: some View {
        Button(action: onTap) {
            AdibasaCard(padding: 14, cornerRadius: 18) {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 8) {
                            Text(entry.word)
                                .font(AdibasaTheme.heading(18))
                                .foregroundStyle(AdibasaTheme.brandBrown)

                            AdibasaTagPill(
                                text: entry.registerBadge,
                                tint: entry.isKrama ? AdibasaTheme.gold : AdibasaTheme.brandGreen
                            )
                        }

                        Text(entry.definition)
                            .font(AdibasaTheme.bodyMedium(14.5))
                            .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.82))
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                    }

                    Spacer()

                    Button(action: onToggleBookmark) {
                        Image(systemName: isBookmarked ? "bookmark.fill" : "bookmark")
                            .font(.body)
                            .foregroundStyle(isBookmarked ? AdibasaTheme.gold : AdibasaTheme.brandBrown.opacity(0.4))
                            .padding(4)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .buttonStyle(.plain)
    }
}
