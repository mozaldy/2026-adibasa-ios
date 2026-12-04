import SwiftUI

struct UserMemorySheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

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
                            Label("Memori Lokal ing Perangkat", systemImage: "lock.shield.fill")
                                .font(AdibasaTheme.subheading(14))
                                .foregroundStyle(AdibasaTheme.brandGreenDark)
                            Text("Fakta iki disimpen lokal ing iPhone-mu lan dilebokake dadi konteks supaya kanca ngobrolmu kelingan preferensimu.")
                                .font(.caption)
                                .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.75))
                        }
                        .listRowBackground(AdibasaTheme.surfaceCard)
                    }

                    Section("Tambah Fakta Anyar") {
                        HStack(spacing: 10) {
                            TextField("Conto: jenengku Aldy, gak suka kopi", text: $newFactText)
                                .font(AdibasaTheme.body(15))
                                .submitLabel(.done)
                                .onSubmit { addNewFact() }

                            Button("Tambah") {
                                addNewFact()
                            }
                            .font(AdibasaTheme.label(14))
                            .foregroundStyle(AdibasaTheme.brandGreen)
                            .disabled(newFactText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        }
                        .listRowBackground(AdibasaTheme.surfaceCard)
                    }

                    Section("Fakta Sing Kesimpen (\(appState.chatStore.userFacts.count))") {
                        if appState.chatStore.userFacts.isEmpty {
                            Text("Durung ana fakta. Tambah info singkat supaya obrolan luwih nyambung.")
                                .font(.subheadline)
                                .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.6))
                                .listRowBackground(AdibasaTheme.surfaceCard)
                        } else {
                            ForEach(Array(appState.chatStore.userFacts.enumerated()), id: \.offset) { index, fact in
                                HStack {
                                    Image(systemName: "sparkle")
                                        .font(.caption)
                                        .foregroundStyle(AdibasaTheme.brandGreen)
                                    Text(fact)
                                        .font(AdibasaTheme.bodyMedium(15))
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

                    Section("Saran Cepat") {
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
                                        .font(AdibasaTheme.bodyMedium(14))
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
                                appState.chatStore.clearFacts()
                                Haptics.medium()
                            } label: {
                                Label("Busak Kabeh Fakta", systemImage: "trash")
                            }
                            .listRowBackground(AdibasaTheme.surfaceCard)
                        }
                    }
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("Tentang Kamu")
            .navigationBarTitleDisplayMode(.inline)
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
