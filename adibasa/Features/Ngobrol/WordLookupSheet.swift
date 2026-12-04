import SwiftUI

struct WordLookupSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    let word: String
    let onPracticeWord: (DictionaryEntry) -> Void

    private var lookup: DictionaryStore.LookupResult {
        appState.dictionaryStore.lookup(word: word)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AdibasaTheme.surfaceCream.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        if let exact = lookup.exactMatch {
                            entryCard(exact, isPrimary: true)
                        } else {
                            AdibasaCard(padding: 18) {
                                VStack(alignment: .leading, spacing: 8) {
                                    Text("\"\(word)\"")
                                        .font(AdibasaTheme.heading(22))
                                        .foregroundStyle(AdibasaTheme.brandBrown)
                                    Text("Tembung iki durung ditemokake persis ing kamus offline (bisa dadi basa Indonesia, jeneng panggonan, utawa slang Arekan).")
                                        .font(AdibasaTheme.bodyMedium(14))
                                        .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.75))
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }

                        if !lookup.relatedMatches.isEmpty {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("Tembung sing cedhak ing Kamus")
                                    .font(AdibasaTheme.subheading(15))
                                    .foregroundStyle(AdibasaTheme.brandBrown)
                                    .padding(.horizontal, 4)

                                ForEach(lookup.relatedMatches) { related in
                                    entryCard(related, isPrimary: false)
                                }
                            }
                        }
                    }
                    .padding(16)
                }
            }
            .navigationTitle("Kamus Cepat")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Tutup") { dismiss() }
                        .foregroundStyle(AdibasaTheme.brandBrown)
                }
            }
        }
    }

    private func entryCard(_ entry: DictionaryEntry, isPrimary: Bool) -> some View {
        let isBookmarked = appState.dictionaryStore.isBookmarked(entry)

        return AdibasaCard(padding: 16) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(entry.word)
                            .font(AdibasaTheme.displayTitle(isPrimary ? 26 : 20))
                            .foregroundStyle(AdibasaTheme.brandBrown)

                        HStack(spacing: 6) {
                            AdibasaTagPill(
                                text: entry.registerBadge,
                                tint: entry.isKrama ? AdibasaTheme.gold : AdibasaTheme.brandGreen
                            )
                            ForEach(entry.partOfSpeechLabels.prefix(2), id: \.self) { label in
                                AdibasaTagPill(text: label, tint: AdibasaTheme.brandGreenDark)
                            }
                        }
                    }

                    Spacer()

                    Button {
                        Haptics.light()
                        appState.dictionaryStore.toggleBookmark(entry)
                    } label: {
                        Image(systemName: isBookmarked ? "bookmark.fill" : "bookmark")
                            .font(.title3)
                            .foregroundStyle(isBookmarked ? AdibasaTheme.gold : AdibasaTheme.brandBrown.opacity(0.55))
                    }
                    .buttonStyle(.plain)
                }

                Text(entry.definition)
                    .font(AdibasaTheme.bodyMedium(16))
                    .foregroundStyle(AdibasaTheme.brandBrown)

                if !entry.exampleSentence.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Conto ukara")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.6))
                        Text("“\(entry.exampleSentence)”")
                            .font(.system(size: 14.5, weight: .regular, design: .serif).italic())
                            .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.9))
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(AdibasaTheme.surfaceCream.opacity(0.7))
                    )
                }

                if isPrimary {
                    Button {
                        onPracticeWord(entry)
                    } label: {
                        Label("Gawe conto ukara ing Ngobrol", systemImage: "bubble.left.and.text.bubble.right")
                    }
                    .buttonStyle(AdibasaSecondaryButtonStyle())
                }
            }
        }
    }
}
