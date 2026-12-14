import SwiftUI

struct ProfilTabView: View {
    @Environment(AppState.self) private var appState

    @State private var showingAuthSheet = false
    @State private var showingPassport = false
    @State private var showingDressUpSheet = false
    @State private var showingEditNameAlert = false
    @State private var editedName = ""
    @State private var showingSignOutAlert = false

    private var user: AppUser { appState.currentUser }

    var body: some View {
        NavigationStack {
            ZStack {
                AdibasaTheme.surfaceCream.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 16) {
                        profileHeroCard
                        statsGrid
                        Button { showingPassport = true } label: {
                            Label("Paspor belajar", systemImage: "book.closed.fill")
                        }
                        .buttonStyle(AdibasaPrimaryButtonStyle())
                        mascotPickerCard
                        localAICard
                        accountSyncCard
                        preferencesCard
                    }
                    .padding(16)
                }
            }
            .navigationTitle("Profil")
            .navigationBarTitleDisplayMode(.large)
            .sheet(isPresented: $showingPassport) { JourneyPassport() }
            .sheet(isPresented: $showingDressUpSheet) { MascotDressUpSheet() }
            .sheet(isPresented: $showingAuthSheet) {
                AccountAuthSheet()
            }
            .alert("Ubah Nama Panggilan", isPresented: $showingEditNameAlert) {
                TextField("Nama panggilan", text: $editedName)
                Button("Batal", role: .cancel) {}
                Button("Simpan") {
                    appState.updateDisplayName(editedName)
                }
            }
            .alert("Keluar dari Akun Cloud?", isPresented: $showingSignOutAlert) {
                Button("Batal", role: .cancel) {}
                Button("Keluar", role: .destructive) {
                    appState.signOutToGuest()
                }
            } message: {
                Text("Progresmu ing perangkat iki tetep aman lan bisa diterusake minangka Tamu.")
            }
        }
    }

    // MARK: - Profile Hero

    private var profileHeroCard: some View {
        AdibasaCard(padding: 18) {
            HStack(spacing: 16) {
                Button {
                    Haptics.light()
                    showingDressUpSheet = true
                } label: {
                    ZStack {
                        Circle().fill(AdibasaTheme.surfaceCream)
                        RiveMascotView(
                            character: user.personaCharacter,
                            outfit: user.mascotOutfit,
                            state: .happy,
                            framing: .fullBody
                        )
                    }
                    .frame(width: 84, height: 84)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Ganti Karakter & Baju")

                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 6) {
                        Text(user.displayName)
                            .font(AdibasaTheme.displayTitle(22))
                            .foregroundStyle(AdibasaTheme.brandBrown)

                        Button {
                            editedName = user.displayName
                            showingEditNameAlert = true
                        } label: {
                            Image(systemName: "pencil.circle.fill")
                                .foregroundStyle(AdibasaTheme.brandGreen)
                        }
                        .buttonStyle(.plain)
                    }

                    Text(user.personaCharacter.tagline)
                        .font(AdibasaTheme.caption(13))
                        .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.7))

                    AdibasaTagPill(
                        text: appState.isSignedIn ? (user.email ?? "Tersinkronisasi") : "Mode Tamu (Lokal)",
                        icon: appState.isSignedIn ? "icloud.fill" : "iphone",
                        tint: appState.isSignedIn ? AdibasaTheme.brandGreenDark : AdibasaTheme.bronze
                    )
                }
                Spacer()
            }
        }
    }

    // MARK: - Stats Grid

    private var statsGrid: some View {
        let p = user.progress
        return LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
            statTile(title: "Streak Harian", value: "\(p.currentStreak) hari", icon: "flame.fill", tint: .orange)
            statTile(title: "Rekor Streak", value: "\(p.highestStreak) hari", icon: "trophy.fill", tint: AdibasaTheme.gold)
            statTile(title: "Total Bintang", value: "\(p.totalStars)", icon: "star.fill", tint: AdibasaTheme.gold)
            statTile(title: "Kosakata", value: "\(p.learnedWords.count) kata", icon: "book.closed.fill", tint: AdibasaTheme.brandGreen)
        }
    }

    private func statTile(title: String, value: String, icon: String, tint: Color) -> some View {
        AdibasaCard(padding: 14, cornerRadius: 18) {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: icon)
                    .font(.title3)
                    .foregroundStyle(tint)
                Text(value)
                    .font(AdibasaTheme.heading(20))
                    .foregroundStyle(AdibasaTheme.brandBrown)
                Text(title)
                    .font(.caption)
                    .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.68))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - Mascot Picker & Dress-Up Studio (Adi / Rasonk / King)

    private var mascotPickerCard: some View {
        AdibasaCard(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Karakter & Baju")
                        .font(AdibasaTheme.subheading(16))
                        .foregroundStyle(AdibasaTheme.brandBrown)
                    Spacer()
                    Button {
                        Haptics.light()
                        showingDressUpSheet = true
                    } label: {
                        AdibasaTagPill(
                            text: "Ganti Baju",
                            icon: "tshirt.fill",
                            tint: AdibasaTheme.brandGreen
                        )
                    }
                    .buttonStyle(.plain)
                }

                HStack(spacing: 10) {
                    ForEach(PersonaCharacter.allCases) { mascot in
                        let isSelected = user.personaCharacter == mascot
                        Button {
                            Haptics.medium()
                            appState.updateMascot(mascot)
                        } label: {
                            VStack(spacing: 6) {
                                RiveMascotView(
                                    character: mascot,
                                    outfit: user.mascotOutfit,
                                    state: isSelected ? .happy : .idle,
                                    framing: .fullBody
                                )
                                .frame(width: 74, height: 74)
                                Text(mascot.displayName)
                                    .font(AdibasaTheme.label(13))
                                    .foregroundStyle(AdibasaTheme.brandBrown)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .fill(isSelected ? AdibasaTheme.brandGreen.opacity(0.15) : AdibasaTheme.surfaceCream.opacity(0.6))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .strokeBorder(isSelected ? AdibasaTheme.brandGreen : .clear, lineWidth: 2)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }

                Button {
                    Haptics.light()
                    showingDressUpSheet = true
                } label: {
                    Label("Ganti Karakter & Baju", systemImage: "sparkles")
                }
                .buttonStyle(AdibasaSecondaryButtonStyle())
            }
        }
    }

    // MARK: - Local AI Manager Entry

    private var localAICard: some View {
        NavigationLink {
            ModelManagerView()
        } label: {
            AdibasaCard(padding: 16) {
                HStack(spacing: 14) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(AdibasaTheme.brandGreen.gradient)
                            .frame(width: 48, height: 48)
                        Image(systemName: "cpu.fill")
                            .font(.title3)
                            .foregroundStyle(.white)
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        Text("Asisten AI Offline")
                            .font(AdibasaTheme.subheading(15.5))
                            .foregroundStyle(AdibasaTheme.brandBrown)
                        Text(modelStatusSubtitle)
                            .font(.caption)
                            .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.7))
                    }

                    Spacer()

                    Image(systemName: "chevron.right")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.45))
                }
            }
        }
        .buttonStyle(.plain)
    }

    private var modelStatusSubtitle: String {
        switch appState.modelManager.state {
        case .ready(_, let source):
            return "Terpasang (\(AdibasaModelSpec.formattedSize)) • \(source.rawValue)"
        case .downloading(let progress, _, _):
            return "Mengunduh \(Int(progress * 100))%..."
        case .paused(let progress, _, _):
            return "Unduhan dijeda (\(Int(progress * 100))%)"
        case .verifying(let progress):
            return "Memeriksa file unduhan (\(Int(progress * 100))%)..."
        case .notInstalled:
            return "Belum diunduh • Kelola penyimpanan & gaya obrolan"
        case .failed:
            return "Unduhan gagal • Ketuk untuk coba lagi"
        }
    }

    // MARK: - Optional Cloud Sync

    private var accountSyncCard: some View {
        AdibasaCard(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label("Sinkronisasi Cloud (Opsional)", systemImage: "icloud.and.arrow.up")
                        .font(AdibasaTheme.subheading(15.5))
                        .foregroundStyle(AdibasaTheme.brandBrown)
                    Spacer()
                    if appState.isSyncingAccount {
                        ProgressView().controlSize(.small)
                    }
                }

                if appState.isSignedIn {
                    Text("Akun tersambung dengan \(user.email ?? "Apple ID"). Progres belajar otomatis dicadangkan.")
                        .font(.caption)
                        .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.75))

                    HStack(spacing: 10) {
                        Button("Sinkronkan") {
                            Task { await appState.syncSignedInUser() }
                        }
                        .buttonStyle(AdibasaSecondaryButtonStyle())

                        Button("Keluar") {
                            showingSignOutAlert = true
                        }
                        .buttonStyle(AdibasaSecondaryButtonStyle())
                    }
                } else {
                    Text("Adibasa bisa dipakai penuh tanpa login. Masuk dengan Apple atau Email hanya jika ingin menyinkronkan progres ke perangkat lain.")
                        .font(.caption)
                        .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.75))

                    Button {
                        showingAuthSheet = true
                    } label: {
                        Label("Masuk / Daftar Akun", systemImage: "person.badge.key.fill")
                    }
                    .buttonStyle(AdibasaSecondaryButtonStyle())
                }
            }
        }
    }

    // MARK: - Preferences

    private var preferencesCard: some View {
        AdibasaCard(padding: 16) {
            VStack(spacing: 12) {
                Toggle(isOn: Binding(
                    get: { !appState.soundManager.isMuted },
                    set: { appState.soundManager.isMuted = !$0 }
                )) {
                    Label("Efek Suara Pelajaran", systemImage: "speaker.wave.2.fill")
                        .font(AdibasaTheme.bodyMedium(15))
                        .foregroundStyle(AdibasaTheme.brandBrown)
                }
                .tint(AdibasaTheme.brandGreen)

                Divider()

                HStack {
                    Text("Versi Aplikasi")
                        .font(AdibasaTheme.caption(13.5))
                        .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.7))
                    Spacer()
                    Text("Versi \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "2.0")")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.65))
                }
            }
        }
    }
}
