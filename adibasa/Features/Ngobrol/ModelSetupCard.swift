import SwiftUI

struct ModelSetupCard: View {
    @Environment(AppState.self) private var appState
    let onOpenDetails: () -> Void

    var body: some View {
        AdibasaCard(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(AdibasaTheme.brandGreen.opacity(0.15))
                            .frame(width: 44, height: 44)
                        Image(systemName: "cpu.fill")
                            .font(.title3)
                            .foregroundStyle(AdibasaTheme.brandGreen)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(AdibasaModelSpec.displayName) Offline")
                            .font(AdibasaTheme.subheading(16))
                            .foregroundStyle(AdibasaTheme.brandBrown)
                        Text("Model AI Jawa Arekan (\(AdibasaModelSpec.formattedSize)) • 100% privat ing iPhone")
                            .font(.caption)
                            .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.7))
                    }
                    Spacer()
                }

                switch appState.modelManager.state {
                case .notInstalled:
                    HStack(spacing: 10) {
                        Button {
                            Haptics.medium()
                            appState.modelManager.startDownload()
                        } label: {
                            Label("Unduh Model (\(AdibasaModelSpec.formattedSize))", systemImage: "arrow.down.circle.fill")
                        }
                        .buttonStyle(AdibasaPrimaryButtonStyle())

                        Button {
                            onOpenDetails()
                        } label: {
                            Image(systemName: "slider.horizontal.3")
                                .font(.body.weight(.semibold))
                                .foregroundStyle(AdibasaTheme.brandBrown)
                                .frame(width: 48, height: 48)
                                .background(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .fill(AdibasaTheme.surfaceCream)
                                )
                        }
                        .buttonStyle(.plain)
                    }

                case .downloading(let progress, let written, let total):
                    VStack(alignment: .leading, spacing: 8) {
                        ProgressView(value: progress)
                            .tint(AdibasaTheme.brandGreen)
                        HStack {
                            Text("\(ByteCountFormatter.string(fromByteCount: written, countStyle: .file)) / \(ByteCountFormatter.string(fromByteCount: total, countStyle: .file))")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.75))
                            Spacer()
                            Button("Jeda") {
                                appState.modelManager.pauseDownload()
                            }
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AdibasaTheme.brandBrown)
                        }
                    }

                case .paused(let progress, let written, let total):
                    VStack(alignment: .leading, spacing: 8) {
                        ProgressView(value: progress)
                            .tint(AdibasaTheme.bronze)
                        HStack {
                            Text("Dijeda • \(ByteCountFormatter.string(fromByteCount: written, countStyle: .file)) / \(ByteCountFormatter.string(fromByteCount: total, countStyle: .file))")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.75))
                            Spacer()
                            Button("Lanjutkan") {
                                appState.modelManager.startDownload()
                            }
                            .font(.caption.weight(.bold))
                            .foregroundStyle(AdibasaTheme.brandGreen)
                        }
                    }

                case .verifying(let progress):
                    VStack(alignment: .leading, spacing: 6) {
                        ProgressView(value: progress)
                            .tint(AdibasaTheme.brandGreenDark)
                        Text("Memverifikasi integritas SHA-256 (\(Int(progress * 100))%)...")
                            .font(.caption)
                            .foregroundStyle(AdibasaTheme.brandGreenDark)
                    }

                case .failed(let message):
                    VStack(alignment: .leading, spacing: 8) {
                        Text(message)
                            .font(.caption)
                            .foregroundStyle(AdibasaTheme.destructiveText)
                        Button {
                            appState.modelManager.startDownload()
                        } label: {
                            Label("Coba Unduh Lagi", systemImage: "arrow.clockwise")
                        }
                        .buttonStyle(AdibasaPrimaryButtonStyle())
                    }

                case .ready:
                    EmptyView()
                }
            }
        }
    }
}
