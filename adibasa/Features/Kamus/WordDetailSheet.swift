import SwiftUI

struct WordDetailSheet: View {
    @Environment(\.dismiss) private var dismiss
    let entry: DictionaryEntry
    let onPracticeInNgobrol: (DictionaryEntry) -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                WordMeanings(entry: entry, practice: onPracticeInNgobrol)
                    .padding(16)
            }
            .background(AdibasaTheme.surfaceCream)
            .navigationTitle("Arti kata")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Tutup") { dismiss() }
                }
            }
        }
    }
}

struct BookmarkButton: View {
    @Environment(AppState.self) private var appState
    let entry: DictionaryEntry

    var body: some View {
        let store = appState.dictionaryStore
        let saved = store.isBookmarked(entry)
        Button {
            store.toggleBookmark(entry)
            Haptics.light()
        } label: {
            Image(systemName: saved ? "bookmark.fill" : "bookmark")
                .font(.title3)
                .foregroundStyle(AdibasaTheme.brandGreenDark)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(saved ? "Hapus \(entry.word) dari simpanan" : "Simpan kata \(entry.word)")
        .accessibilityValue(saved ? "Tersimpan" : "Belum tersimpan")
    }
}

struct WordMeanings: View {
    @Environment(AppState.self) private var appState
    let entry: DictionaryEntry
    let practice: (DictionaryEntry) -> Void

    var body: some View {
        let meanings = appState.dictionaryStore.meanings(of: entry)
        // Lead with the sense that matched an Indonesian query or register filter.
        let ordered = [entry] + meanings.filter { $0 != entry }
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(entry.word)
                    .font(AdibasaTheme.displayTitle)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                BookmarkButton(entry: entry)
            }
            ForEach(ordered, id: \.self) { meaning in
                AdibasaCard {
                    VStack(alignment: .leading, spacing: 12) {
                        if meaning.definition.isEmpty {
                            Text("Arti kata ini belum tersedia di kamus.")
                                .foregroundStyle(AdibasaTheme.secondaryInk)
                        } else {
                            Text(([meaning.registerBadge] + meaning.partOfSpeechLabels).joined(separator: " · "))
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(AdibasaTheme.brandGreenDark)
                            Text(meaning.definition).font(.body.weight(.medium))
                        }
                        if !meaning.exampleSentence.isEmpty {
                            Text("“\(meaning.exampleSentence)”")
                                .font(.system(.body, design: .serif).italic())
                                .foregroundStyle(AdibasaTheme.secondaryInk)
                        }
                        if let scene = CafeLesson.replay(for: meaning.id) {
                            CafeSceneView(scene: scene)
                            Text(scene.explanation)
                                .font(.subheadline)
                                .foregroundStyle(AdibasaTheme.secondaryInk)
                        }
                        Button {
                            practice(meaning)
                        } label: {
                            Label("Latih di Ngobrol", systemImage: "bubble.left.and.text.bubble.right")
                        }
                        .buttonStyle(AdibasaPrimaryButtonStyle())
                        .accessibilityHint(CafeLesson.practice(for: meaning.id) != nil ? "Latihan bersama Bima di kafe" : meaning.definition.isEmpty
                            ? "Siapkan draf untuk berlatih kata \(meaning.word)"
                            : "Siapkan draf untuk arti \(meaning.definition)")
                    }
                }
            }
        }
        .foregroundStyle(AdibasaTheme.brandBrown)
    }
}
