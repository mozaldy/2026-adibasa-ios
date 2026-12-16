import SwiftUI

struct WordLookupSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    let word: String
    var sentence: String? = nil
    let onPracticeWord: (DictionaryEntry) -> Void

    var body: some View {
        let lookup = appState.dictionaryStore.lookup(word: word, inSentence: sentence)
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let exact = lookup.exactMatch {
                        if exact.id != JavaneseWordTokenizer.cleanWord(word) {
                            Text("Kemungkinan kata dasar dari “\(word)”")
                                .font(.subheadline)
                                .foregroundStyle(AdibasaTheme.secondaryInk)
                        }
                        WordMeanings(entry: exact, practice: onPracticeWord)
                    } else {
                        Text("“\(word)” belum ada di Kamus.")
                            .font(AdibasaTheme.heading)
                    }
                    if !lookup.relatedMatches.isEmpty {
                        Text("Kata terkait").font(.headline)
                        ForEach(lookup.relatedMatches) { entry in
                            DisclosureGroup(entry.word) {
                                WordMeanings(entry: entry, practice: onPracticeWord)
                            }
                            Divider()
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
                .foregroundStyle(AdibasaTheme.brandBrown)
            }
            .background(AdibasaTheme.surfaceCream)
            .navigationTitle("Kamus cepat")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Tutup") { dismiss() }
                }
            }
        }
    }
}
