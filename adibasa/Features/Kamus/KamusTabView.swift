import SwiftUI

struct KamusTabView: View {
    @Environment(AppState.self) private var appState

    @State private var searchText = ""
    @State private var selectedFilter: DictionaryFilter = .all
    @State private var selectedEntry: DictionaryEntry?

    private var store: DictionaryStore { appState.dictionaryStore }
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let entries = store.filteredEntries(query: searchText, filter: selectedFilter)
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    if searchText.isEmpty && selectedFilter == .all, let word = store.wordOfTheDay() {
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

                    filters
                    if !store.isLoaded {
                        ContentUnavailableView("Kamus belum tersedia", systemImage: "book.closed",
                                               description: Text("Coba buka kembali Adibasa."))
                    } else if entries.isEmpty {
                        emptyResults
                    } else {
                        Text("\(entries.count) kata")
                            .font(.subheadline)
                            .foregroundStyle(AdibasaTheme.secondaryInk)
                        ForEach(entries) { entry in
                            wordRow(entry)
                            Divider()
                        }
                    }
                }
                .padding(16)
            }
            .background(AdibasaTheme.surfaceCream)
            .navigationTitle("Kamus")
            .searchable(text: $searchText, prompt: "Cari kata Jawa atau Indonesia")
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

    private var filters: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout(spacing: 8))
        return layout {
            ForEach([DictionaryFilter.all, .bookmarked]) { filter in
                let selected = selectedFilter == filter
                Button {
                    selectedFilter = filter
                } label: {
                    HStack(spacing: 5) {
                        if selected { Image(systemName: "checkmark") }
                        Text(filter.rawValue)
                    }
                    .font(.subheadline.bold())
                    .foregroundStyle(selected ? AdibasaTheme.onAction : AdibasaTheme.brandBrown)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 44)
                    .background(selected ? AdibasaTheme.brandGreen : AdibasaTheme.surfaceCard, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
            if !typeSize.isAccessibilitySize { Spacer() }
            Menu {
                Picker("Filter", selection: $selectedFilter) {
                    ForEach(DictionaryFilter.allCases) { filter in
                        Label(filter.rawValue, systemImage: filter.icon).tag(filter)
                    }
                }
            } label: {
                let active = selectedFilter != .all && selectedFilter != .bookmarked
                Label(active ? selectedFilter.rawValue : "Filter", systemImage: "line.3.horizontal.decrease")
                    .font(.subheadline.bold())
                    .frame(minHeight: 44)
            }
        }
    }

    private var emptyResults: some View {
        VStack(spacing: 12) {
            if selectedFilter == .bookmarked && store.bookmarkedWords.isEmpty {
                Label("Belum ada kata tersimpan", systemImage: "bookmark")
                Text("Ketuk penanda di samping kata untuk menyimpannya.")
                    .font(.body)
            } else {
                Text(searchText.isEmpty ? "Belum ada hasil" : "Tidak ada hasil untuk “\(searchText)”")
            }
            if selectedFilter != .all {
                Button("Cari di semua kata") { selectedFilter = .all }
                    .buttonStyle(AdibasaSecondaryButtonStyle())
            }
        }
        .font(.headline)
        .foregroundStyle(AdibasaTheme.brandBrown)
        .multilineTextAlignment(.center)
        .padding(.vertical, 24)
        .frame(maxWidth: .infinity)
    }

    private func wordRow(_ entry: DictionaryEntry, featured: Bool = false) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Button {
                selectedEntry = entry
            } label: {
                VStack(alignment: .leading, spacing: 5) {
                    Text(entry.word)
                        .font(featured ? AdibasaTheme.displayTitle : AdibasaTheme.word)
                    let count = store.meanings(of: entry).count
                    Text(count > 1 ? "\(entry.registerBadge) · \(count) arti" : entry.registerBadge)
                        .font(.caption.bold())
                        .foregroundStyle(AdibasaTheme.brandGreenDark)
                    Text(entry.definition)
                        .font(.body)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                }
                .multilineTextAlignment(.leading)
                .foregroundStyle(AdibasaTheme.brandBrown)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            BookmarkButton(entry: entry)
        }
    }
}
