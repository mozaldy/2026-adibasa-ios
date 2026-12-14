import SwiftUI

struct UserMemorySheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    @State private var confirmingClear = false
    @State private var newFactText = ""

    private let suggestions = [
        "Lagi sinau basa Jawa Ngoko Arekan",
        "Suka kuliner pedes karo rawon",
        "Gak suka kopi pait, luwih seneng es teh",
        "Tinggal nang Surabaya",
        "Seneng nongkrong nang warkop bengi",
    ]

    var body: some View {
        NavigationStack {
            ZStack {
                AdibasaTheme.surfaceCream.ignoresSafeArea()

                List {
                    Section {
                        VStack(alignment: .leading, spacing: 6) {
                            Label("Catatan untuk teman ngobrol", systemImage: "lock.shield.fill")
                                .font(AdibasaTheme.subheading)
                                .foregroundStyle(AdibasaTheme.brandGreenDark)
                            Text("Semua teman AI bisa menggunakan catatan ini agar obrolan lebih sesuai denganmu. Catatan tersimpan di iPhone ini.")
                                .font(.caption)
                                .foregroundStyle(AdibasaTheme.secondaryInk)
                        }
                        .listRowBackground(AdibasaTheme.surfaceCard)
                    }

                    Section("Tambah catatan") {
                        HStack(spacing: 10) {
                            TextField("Misalnya, aku suka rawon", text: $newFactText)
                                .font(.body)
                                .submitLabel(.done)
                                .onSubmit { addNewFact() }

                            Button("Tambah") {
                                addNewFact()
                            }
                            .font(AdibasaTheme.label)
                            .foregroundStyle(AdibasaTheme.brandGreen)
                            .disabled(newFactText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        }
                        .listRowBackground(AdibasaTheme.surfaceCard)
                    }

                    Section("Catatan tersimpan (\(appState.chatStore.userFacts.count))") {
                        if appState.chatStore.userFacts.isEmpty {
                            Text("Belum ada catatan. Pilih saran di bawah atau tulis sendiri.")
                                .font(.subheadline)
                                .foregroundStyle(AdibasaTheme.secondaryInk)
                                .listRowBackground(AdibasaTheme.surfaceCard)
                        } else {
                            ForEach(Array(appState.chatStore.userFacts.enumerated()), id: \.offset) { index, fact in
                                HStack {
                                    Image(systemName: "sparkle")
                                        .font(.caption)
                                        .foregroundStyle(AdibasaTheme.brandGreen)
                                    Text(fact)
                                        .font(.body.weight(.medium))
                                        .foregroundStyle(AdibasaTheme.brandBrown)
                                }
                                .listRowBackground(AdibasaTheme.surfaceCard)
                                .swipeActions(edge: .trailing) {
                                    Button(role: .destructive) {
                                        appState.chatStore.removeFact(at: index)
                                    } label: {
                                        Label("Hapus", systemImage: "trash")
                                    }
                                }
                            }
                        }
                    }

                    Section("Saran") {
                        ForEach(suggestions, id: \.self) { suggestion in
                            let alreadyAdded = appState.chatStore.userFacts.contains {
                                $0.caseInsensitiveCompare(suggestion) == .orderedSame
                            }
                            Button {
                                Haptics.light()
                                appState.chatStore.addFact(suggestion)
                            } label: {
                                HStack {
                                    Text(suggestion)
                                        .font(.subheadline.weight(.medium))
                                        .foregroundStyle(AdibasaTheme.brandBrown)
                                    Spacer()
                                    Image(systemName: alreadyAdded ? "checkmark.circle.fill" : "plus.circle")
                                        .foregroundStyle(AdibasaTheme.brandGreen)
                                }
                            }
                            .disabled(alreadyAdded)
                            .listRowBackground(AdibasaTheme.surfaceCard)
                        }
                    }

                    if !appState.chatStore.userFacts.isEmpty {
                        Section {
                            Button(role: .destructive) {
                                confirmingClear = true
                            } label: {
                                Label("Hapus semua catatan", systemImage: "trash")
                            }
                            .listRowBackground(AdibasaTheme.surfaceCard)
                        }
                    }
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("Tentang kamu")
            .navigationBarTitleDisplayMode(.inline)
            .alert("Hapus semua catatan?", isPresented: $confirmingClear) {
                Button("Batal", role: .cancel) {}
                Button("Hapus \(appState.chatStore.userFacts.count) catatan", role: .destructive) {
                    appState.chatStore.clearFacts()
                    Haptics.medium()
                }
            } message: {
                Text("Catatan tidak bisa dikembalikan. Riwayat obrolan tetap tersimpan.")
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Selesai") { dismiss() }
                        .foregroundStyle(AdibasaTheme.brandBrown)
                }
            }
        }
    }

    private func addNewFact() {
        let trimmed = newFactText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        Haptics.light()
        appState.chatStore.addFact(trimmed)
        newFactText = ""
    }
}
