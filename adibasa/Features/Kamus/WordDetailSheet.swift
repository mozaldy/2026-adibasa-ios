import SwiftUI

struct WordDetailSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    let entry: DictionaryEntry
    let onPracticeInNgobrol: (DictionaryEntry) -> Void

    private var isBookmarked: Bool {
        appState.dictionaryStore.isBookmarked(entry)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AdibasaTheme.surfaceCream.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        AdibasaCard(padding: 20) {
                            VStack(alignment: .leading, spacing: 12) {
                                HStack(alignment: .top) {
                                    VStack(alignment: .leading, spacing: 8) {
                                        Text(entry.word)
                                            .font(AdibasaTheme.displayTitle(32))
                                            .foregroundStyle(AdibasaTheme.brandBrown)

                                        HStack(spacing: 6) {
                                            AdibasaTagPill(
                                                text: entry.registerBadge,
                                                tint: entry.isKrama ? AdibasaTheme.gold : AdibasaTheme.brandGreen
                                            )
                                            ForEach(entry.partOfSpeechLabels, id: \.self) { label in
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
                                            .font(.title2)
                                            .foregroundStyle(isBookmarked ? AdibasaTheme.gold : AdibasaTheme.brandBrown.opacity(0.5))
                                    }
                                    .buttonStyle(.plain)
                                }

                                Divider()

                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Arti Bahasa Indonesia")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.6))
                                    Text(entry.definition)
                                        .font(AdibasaTheme.bodyMedium(17))
                                        .foregroundStyle(AdibasaTheme.brandBrown)
                                }

                                if !entry.exampleSentence.isEmpty {
                                    VStack(alignment: .leading, spacing: 6) {
                                        Text("Conto Ukara")
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.6))
                                        Text("“\(entry.exampleSentence)”")
                                            .font(.system(size: 16, weight: .regular, design: .serif).italic())
                                            .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.92))
                                    }
                                    .padding(14)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .fill(AdibasaTheme.surfaceCream.opacity(0.75))
                                    )
                                }
                            }
                        }

                        Button {
                            onPracticeInNgobrol(entry)
                        } label: {
                            Label("Latih di Ngobrol", systemImage: "bubble.left.and.text.bubble.right.fill")
                        }
                        .buttonStyle(AdibasaPrimaryButtonStyle())
                    }
                    .padding(16)
                }
            }
            .navigationTitle("Detail Kata")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Tutup") { dismiss() }
                        .foregroundStyle(AdibasaTheme.brandBrown)
                }
            }
        }
    }
}
