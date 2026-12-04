import SwiftUI

struct ModelManagerView: View {
    @Environment(AppState.self) private var appState

    @State private var showingDeleteAlert = false
    @State private var isUnloading = false

    var body: some View {
        ZStack {
            AdibasaTheme.surfaceCream.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 16) {
                    statusHeroCard
                    hardwareDiagnosticsCard
                    generationTuningCard
                }
                .padding(16)
            }
        }
        .navigationTitle("Model AI Lokal")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            appState.modelManager.refreshStatus()
        }
        .alert("Hapus File Model \(AdibasaModelSpec.displayName)?", isPresented: $showingDeleteAlert) {
            Button("Batal", role: .cancel) {}
            Button("Hapus (\(AdibasaModelSpec.formattedSize))", role: .destructive) {
                Task {
                    await appState.lmEngine.unload()
                    appState.modelManager.deleteDownloadedModel()
                }
            }
        } message: {
            Text("Ruang penyimpanan akan dibebaskan. Kamu bisa mengunduh ulang kapan saja.")
        }
    }

    // MARK: - Status & Download Controls

    private var statusHeroCard: some View {
        AdibasaCard(padding: 18) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(AdibasaTheme.brandGreen.gradient)
                            .frame(width: 52, height: 52)
                        Image(systemName: "cpu.fill")
                            .font(.title2)
                            .foregroundStyle(.white)
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        Text(AdibasaModelSpec.displayName)
                            .font(AdibasaTheme.heading(20))
                            .foregroundStyle(AdibasaTheme.brandBrown)
                        Text(AdibasaModelSpec.subtitle)
                            .font(.caption)
                            .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.72))
                    }
                    Spacer()
                }

                Text("Model bahasa Jawa Ngoko Arekan yang dilatih khusus dan berjalan 100% di dalam perangkat tanpa mengirim chat ke server.")
                    .font(AdibasaTheme.bodyMedium(14))
                    .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.85))

                Divider()

                switch appState.modelManager.state {
                case .ready(_, let source):
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            AdibasaTagPill(text: "Siap Dipakai", icon: "checkmark.circle.fill", tint: AdibasaTheme.brandGreenDark)
                            AdibasaTagPill(text: source.rawValue, tint: AdibasaTheme.brandGreen)
                            Spacer()
                            Text(AdibasaModelSpec.formattedSize)
                                .font(.caption.monospacedDigit().weight(.semibold))
                                .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.75))
                        }

                        HStack(spacing: 10) {
                            Button {
                                isUnloading = true
                                Task {
                                    await appState.lmEngine.unload()
                                    isUnloading = false
                                    Haptics.light()
                                }
                            } label: {
                                Label(isUnloading ? "Melepas..." : "Bebaskan RAM", systemImage: "memorychip")
                            }
                            .buttonStyle(AdibasaSecondaryButtonStyle())

                            if source == .downloaded {
                                Button(role: .destructive) {
                                    showingDeleteAlert = true
                                } label: {
                                    Label("Hapus", systemImage: "trash")
                                }
                                .buttonStyle(AdibasaSecondaryButtonStyle())
                            }
                        }
                    }

                case .notInstalled:
                    Button {
                        Haptics.medium()
                        appState.modelManager.startDownload()
                    } label: {
                        Label("Unduh \(AdibasaModelSpec.displayName) (\(AdibasaModelSpec.formattedSize))", systemImage: "arrow.down.circle.fill")
                    }
                    .buttonStyle(AdibasaPrimaryButtonStyle())

                case .downloading(let progress, let written, let total):
                    VStack(alignment: .leading, spacing: 10) {
                        ProgressView(value: progress)
                            .tint(AdibasaTheme.brandGreen)
                        HStack {
                            Text("\(Int(progress * 100))% • \(ByteCountFormatter.string(fromByteCount: written, countStyle: .file)) / \(ByteCountFormatter.string(fromByteCount: total, countStyle: .file))")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.8))
                            Spacer()
                        }
                        HStack(spacing: 10) {
                            Button("Jeda") { appState.modelManager.pauseDownload() }
                                .buttonStyle(AdibasaSecondaryButtonStyle())
                            Button("Batal", role: .destructive) { appState.modelManager.cancelDownload() }
                                .buttonStyle(AdibasaSecondaryButtonStyle())
                        }
                    }

                case .paused(let progress, let written, let total):
                    VStack(alignment: .leading, spacing: 10) {
                        ProgressView(value: progress)
                            .tint(AdibasaTheme.bronze)
                        Text("Dijeda pada \(Int(progress * 100))% (\(ByteCountFormatter.string(fromByteCount: written, countStyle: .file)) / \(ByteCountFormatter.string(fromByteCount: total, countStyle: .file)))")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.75))
                        HStack(spacing: 10) {
                            Button("Lanjutkan") { appState.modelManager.startDownload() }
                                .buttonStyle(AdibasaPrimaryButtonStyle())
                            Button("Batal", role: .destructive) { appState.modelManager.cancelDownload() }
                                .buttonStyle(AdibasaSecondaryButtonStyle())
                        }
                    }

                case .verifying(let progress):
                    VStack(alignment: .leading, spacing: 8) {
                        ProgressView(value: progress)
                            .tint(AdibasaTheme.brandGreenDark)
                        Text("Memverifikasi checksum SHA-256 (\(Int(progress * 100))%)...")
                            .font(.caption)
                            .foregroundStyle(AdibasaTheme.brandGreenDark)
                    }

                case .failed(let message):
                    VStack(alignment: .leading, spacing: 10) {
                        Text(message)
                            .font(.caption)
                            .foregroundStyle(AdibasaTheme.destructiveText)
                        Button("Coba Unduh Lagi") {
                            appState.modelManager.startDownload()
                        }
                        .buttonStyle(AdibasaPrimaryButtonStyle())
                    }
                }
            }
        }
    }

    // MARK: - Device RAM & Storage Diagnostics

    private var hardwareDiagnosticsCard: some View {
        AdibasaCard(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                Text("Kesiapan Perangkat")
                    .font(AdibasaTheme.subheading(16))
                    .foregroundStyle(AdibasaTheme.brandBrown)

                HStack {
                    Label("RAM Perangkat", systemImage: "memorychip")
                        .font(AdibasaTheme.bodyMedium(14.5))
                        .foregroundStyle(AdibasaTheme.brandBrown)
                    Spacer()
                    Text(String(format: "%.1f GB", AdibasaModelSpec.deviceRAMGigabytes))
                        .font(.subheadline.monospacedDigit().weight(.semibold))
                        .foregroundStyle(AdibasaModelSpec.meetsRecommendedRAM ? AdibasaTheme.brandGreenDark : AdibasaTheme.bronze)
                }

                if !AdibasaModelSpec.meetsRecommendedRAM {
                    Text("Disarankan iPhone dengan RAM 6 GB+ untuk kecepatan terbaik. Perangkat ini tetap bisa menjalankan model dengan manajemen memori otomatis.")
                        .font(.caption)
                        .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.72))
                }

                Divider()

                HStack {
                    Label("Penyimpanan Kosong", systemImage: "internaldrive")
                        .font(AdibasaTheme.bodyMedium(14.5))
                        .foregroundStyle(AdibasaTheme.brandBrown)
                    Spacer()
                    Text(ByteCountFormatter.string(fromByteCount: appState.modelManager.freeDiskBytes, countStyle: .file))
                        .font(.subheadline.monospacedDigit().weight(.semibold))
                        .foregroundStyle(AdibasaTheme.brandBrown)
                }

                Divider()

                HStack {
                    Label("SHA-256", systemImage: "checkmark.shield")
                        .font(AdibasaTheme.bodyMedium(14.5))
                        .foregroundStyle(AdibasaTheme.brandBrown)
                    Spacer()
                    Text("\(AdibasaModelSpec.expectedSHA256.prefix(12))…")
                        .font(.caption.monospaced())
                        .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.65))
                }
            }
        }
    }

    // MARK: - Generation Tuning

    private var generationTuningCard: some View {
        @Bindable var chatStore = appState.chatStore

        return AdibasaCard(padding: 16) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("Pengaturan Generasi")
                        .font(AdibasaTheme.subheading(16))
                        .foregroundStyle(AdibasaTheme.brandBrown)
                    Spacer()
                    Button("Reset Default") {
                        Haptics.light()
                        chatStore.resetGenerationSettings()
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AdibasaTheme.brandGreen)
                }

                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Kreativitas (Temperature)")
                            .font(.subheadline)
                            .foregroundStyle(AdibasaTheme.brandBrown)
                        Spacer()
                        Text(String(format: "%.2f", chatStore.generationSettings.temperature))
                            .font(.caption.monospacedDigit().weight(.bold))
                            .foregroundStyle(AdibasaTheme.brandGreenDark)
                    }
                    Slider(
                        value: Binding(
                            get: { Double(chatStore.generationSettings.temperature) },
                            set: { chatStore.generationSettings.temperature = Float($0) }
                        ),
                        in: 0.1...1.1,
                        step: 0.05
                    )
                    .tint(AdibasaTheme.brandGreen)
                }

                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Panjang Maksimum Balasan")
                            .font(.subheadline)
                            .foregroundStyle(AdibasaTheme.brandBrown)
                        Spacer()
                        Text("\(chatStore.generationSettings.maxTokens) token")
                            .font(.caption.monospacedDigit().weight(.bold))
                            .foregroundStyle(AdibasaTheme.brandGreenDark)
                    }
                    Slider(
                        value: Binding(
                            get: { Double(chatStore.generationSettings.maxTokens) },
                            set: { chatStore.generationSettings.maxTokens = Int($0) }
                        ),
                        in: 64...256,
                        step: 16
                    )
                    .tint(AdibasaTheme.brandGreen)
                }

                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Jendela Konteks Obrolan")
                            .font(.subheadline)
                            .foregroundStyle(AdibasaTheme.brandBrown)
                        Spacer()
                        Text("\(chatStore.generationSettings.contextWindowMessages) pesan terakhir")
                            .font(.caption.monospacedDigit().weight(.bold))
                            .foregroundStyle(AdibasaTheme.brandGreenDark)
                    }
                    Slider(
                        value: Binding(
                            get: { Double(chatStore.generationSettings.contextWindowMessages) },
                            set: { chatStore.generationSettings.contextWindowMessages = Int($0) }
                        ),
                        in: 4...16,
                        step: 2
                    )
                    .tint(AdibasaTheme.brandGreen)
                }
            }
        }
    }
}
