import SwiftUI

struct ModelManagerView: View {
    @Environment(AppState.self) private var appState
    @State private var confirmingDelete = false
    @State private var deleteFailed = false
    @State private var deleting = false

    var body: some View {
        let chat = appState.chatStore
        List {
            if case .ready(_, let source) = appState.modelManager.state {
                Section {
                    Label("Siap digunakan", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(AdibasaTheme.brandGreenDark)
                    if source == .downloaded {
                        Button("Hapus unduhan (\(AdibasaModelSpec.formattedSize))", role: .destructive) {
                            confirmingDelete = true
                        }
                        .disabled(deleting)
                    }
                } footer: {
                    Text("Obrolan diproses di iPhone ini. Kamu bisa berlatih tanpa internet.")
                }
                .listRowBackground(AdibasaTheme.surfaceCard)
            } else {
                ModelSetupCard()
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }

            Section("Gaya obrolan") {
                Picker("Gaya jawaban", selection: Binding(
                    get: { chat.generationSettings.temperature < 0.45 ? 0 : chat.generationSettings.temperature <= 0.75 ? 1 : 2 },
                    set: { chat.generationSettings.temperature = [0.3, 0.6, 0.9][$0] }
                )) {
                    Text("Fokus").tag(0)
                    Text("Seimbang").tag(1)
                    Text("Kreatif").tag(2)
                }
                Picker("Panjang jawaban", selection: Binding(
                    get: { chat.generationSettings.maxTokens <= 112 ? 0 : chat.generationSettings.maxTokens <= 192 ? 1 : 2 },
                    set: { chat.generationSettings.maxTokens = [96, 160, 240][$0] }
                )) {
                    Text("Singkat").tag(0)
                    Text("Sedang").tag(1)
                    Text("Panjang").tag(2)
                }
                Button("Kembalikan pengaturan awal") { chat.resetGenerationSettings() }
            }
            .listRowBackground(AdibasaTheme.surfaceCard)
        }
        .scrollContentBackground(.hidden)
        .background(AdibasaTheme.surfaceCream)
        .navigationTitle("Pengaturan obrolan")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { appState.modelManager.refreshStatus() }
        .alert("Hapus unduhan?", isPresented: $confirmingDelete) {
            Button("Batal", role: .cancel) {}
            Button("Hapus unduhan", role: .destructive) {
                deleting = true
                Task {
                    defer { deleting = false }
                    await appState.lmEngine.unload()
                    do { try appState.modelManager.deleteDownloadedModel() }
                    catch { deleteFailed = true }
                }
            }
        } message: {
            Text("Riwayat dan catatanmu tetap tersimpan. Unduh lagi untuk melanjutkan obrolan.")
        }
        .alert("Unduhan belum terhapus", isPresented: $deleteFailed) {
            Button("Tutup", role: .cancel) {}
        } message: {
            Text("Coba hapus unduhan lagi nanti.")
        }
    }
}
