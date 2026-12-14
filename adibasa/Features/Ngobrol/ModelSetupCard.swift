import SwiftUI

/// One download flow for both the welcome screen and chat settings.
struct ModelSetupCard: View {
    @Environment(AppState.self) private var appState
    @State private var confirmingCancel = false

    private var manager: ModelManager { appState.modelManager }

    var body: some View {
        AdibasaCard(padding: 20) {
            VStack(alignment: .leading, spacing: 14) {
                Text("Ngobrol tanpa internet")
                    .font(AdibasaTheme.heading)
                    .foregroundStyle(AdibasaTheme.brandBrown)
                switch manager.state {
                case .notInstalled:
                    Text("Unduh sekali untuk berlatih bahasa Jawa bersama teman AI. Obrolan diproses di iPhone ini.")
                        .foregroundStyle(AdibasaTheme.secondaryInk)
                    Button {
                        manager.startDownload()
                    } label: {
                        Label("Unduh (\(AdibasaModelSpec.formattedSize))", systemImage: "arrow.down.circle")
                    }
                    .buttonStyle(AdibasaPrimaryButtonStyle())
                case .downloading(let progress, _, _):
                    downloadProgress(progress, paused: false)
                case .paused(let progress, _, _):
                    downloadProgress(progress, paused: true)
                case .verifying(let progress):
                    ProgressView("Menyiapkan obrolan…", value: progress)
                case .failed(let message):
                    Label(message, systemImage: "exclamationmark.circle")
                        .foregroundStyle(AdibasaTheme.destructiveText)
                    Button(manager.canResume ? "Lanjutkan unduhan" : "Coba lagi") {
                        manager.startDownload()
                    }
                    .buttonStyle(AdibasaPrimaryButtonStyle())
                case .ready:
                    Label("Siap digunakan", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(AdibasaTheme.brandGreenDark)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .foregroundStyle(AdibasaTheme.brandBrown)
        }
        .alert("Batalkan unduhan?", isPresented: $confirmingCancel) {
            Button("Kembali", role: .cancel) {}
            Button("Batalkan unduhan", role: .destructive) { manager.cancelDownload() }
        } message: {
            Text("Jika dibatalkan, kamu harus mengunduh lagi dari awal.")
        }
    }

    private func downloadProgress(_ progress: Double, paused: Bool) -> some View {
        let status = paused ? "Unduhan dijeda" : "Mengunduh"
        return VStack(spacing: 12) {
            ProgressView("\(status) · \(Int(progress * 100))%", value: progress)
            Button(paused ? "Lanjutkan unduhan" : "Jeda") {
                if paused { manager.startDownload() } else { manager.pauseDownload() }
            }
            .buttonStyle(AdibasaSecondaryButtonStyle())
            Button("Batalkan unduhan", role: .destructive) { confirmingCancel = true }
                .frame(minHeight: 44)
        }
    }
}
