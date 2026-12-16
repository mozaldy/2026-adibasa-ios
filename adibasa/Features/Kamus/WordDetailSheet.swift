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
                let sense = appState.dictionaryStore.resolvedSense(for: meaning)
                let record = sense.map { appState.currentUser.progress.masteryRecord(for: $0.id) }
                AdibasaCard {
                    VStack(alignment: .leading, spacing: 12) {
                        if meaning.definition.isEmpty {
                            Text("Arti kata ini belum tersedia di kamus.")
                                .foregroundStyle(AdibasaTheme.secondaryInk)
                        } else {
                            HStack {
                                Text(([meaning.registerBadge] + meaning.partOfSpeechLabels).joined(separator: " · "))
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(AdibasaTheme.brandGreenDark)
                                Spacer()
                                if let record, record.isIntroduced {
                                    Text(record.status.badgeText)
                                        .font(.caption.bold())
                                        .foregroundStyle(record.isMastered ? AdibasaTheme.successText : AdibasaTheme.brandGreenDark)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(
                                            (record.isMastered ? AdibasaTheme.successBackground : AdibasaTheme.brandGreen.opacity(0.14)),
                                            in: Capsule()
                                        )
                                }
                            }
                            Text(meaning.definition).font(.body.weight(.medium))
                        }
                        if let note = sense?.registerNote, !note.isEmpty {
                            Text(note)
                                .font(.caption)
                                .foregroundStyle(AdibasaTheme.secondaryInk)
                        }
                        if !meaning.exampleSentence.isEmpty {
                            Text("“\(meaning.exampleSentence)”")
                                .font(.system(.body, design: .serif).italic())
                                .foregroundStyle(AdibasaTheme.secondaryInk)
                        }
                        if let record, record.isIntroduced {
                            learningHistoryBox(record: record)
                        }
                        if let scene = sense?.cafeReplayScene ?? CafeLesson.replay(for: meaning.id) {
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
                        .accessibilityHint(
                            CafeLesson.practice(for: meaning.id) != nil
                                ? "Latihan bersama Bima di kafe"
                                : sense?.practiceCard != nil
                                    ? "Latihan percakapan terarah untuk \(meaning.word)"
                                    : meaning.definition.isEmpty
                                        ? "Siapkan draf untuk berlatih kata \(meaning.word)"
                                        : "Siapkan draf untuk arti \(meaning.definition)"
                        )
                    }
                }
            }
        }
        .foregroundStyle(AdibasaTheme.brandBrown)
    }

    private func learningHistoryBox(record: SenseMasteryRecord) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Riwayat belajar")
                .font(.caption.bold())
                .foregroundStyle(AdibasaTheme.brandGreenDark)
            HStack(spacing: 14) {
                Label("Paham mandiri", systemImage: record.hasUnaidedComprehension ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(record.hasUnaidedComprehension ? AdibasaTheme.successText : AdibasaTheme.secondaryInk)
                Label("Pakai mandiri", systemImage: record.hasUnaidedProduction ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(record.hasUnaidedProduction ? AdibasaTheme.successText : AdibasaTheme.secondaryInk)
            }
            .font(.caption.weight(.semibold))
            if record.supportedAttempts > 0 {
                Text("Latihan terbantu: \(record.supportedSuccesses)/\(record.supportedAttempts)")
                    .font(.caption)
                    .foregroundStyle(AdibasaTheme.secondaryInk)
            }
            if let nextReview = record.nextReviewAt {
                let due = nextReview <= Date()
                Text(due ? "Jadwal ulasan: Siap diulang sekarang" : "Jadwal ulasan: \(nextReview.formatted(date: .abbreviated, time: .omitted))")
                    .font(.caption)
                    .foregroundStyle(AdibasaTheme.secondaryInk)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AdibasaTheme.surfaceCream, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}
