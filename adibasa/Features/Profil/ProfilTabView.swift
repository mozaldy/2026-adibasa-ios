import SwiftUI

struct ProfilTabView: View {
    @Environment(AppState.self) private var appState

    @Environment(\.dynamicTypeSize) private var typeSize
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
            .alert("Keluar dari akun?", isPresented: $showingSignOutAlert) {
                Button("Batal", role: .cancel) {}
                Button("Keluar", role: .destructive) {
                    appState.signOutToGuest()
                }
            } message: {
                Text("Progres belajar tetap tersimpan di iPhone ini. Kamu bisa melanjutkan sebagai tamu.")
            }
        }
    }

    // MARK: - Profile Hero

    private var profileHeroCard: some View {
        AdibasaCard(padding: 18) {
            adaptiveRow {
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
                            .font(AdibasaTheme.heading)
                            .foregroundStyle(AdibasaTheme.brandBrown)

                        Button {
                            editedName = user.displayName
                            showingEditNameAlert = true
                        } label: {
                            Image(systemName: "pencil.circle.fill")
                                .foregroundStyle(AdibasaTheme.brandGreen)
                                .frame(width: 44, height: 44)
                                .accessibilityLabel("Ubah nama panggilan")
                        }
                        .buttonStyle(.plain)
                    }

                    Text(appState.isSignedIn ? (user.email ?? "Akun Adibasa") : "Tamu")
                        .foregroundStyle(AdibasaTheme.secondaryInk)
                        .font(.subheadline)
                    Button("Ubah karakter") { showingDressUpSheet = true }
                        .font(.headline)
                        .frame(minHeight: 44)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var adaptiveRow: AnyLayout {
        typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(spacing: 14))
    }

    // MARK: - Stats Grid

    private var statsGrid: some View {
        let p = user.progress
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: typeSize.isAccessibilitySize ? 1 : 2), spacing: 12) {
            statTile(title: "Hari berturut-turut", value: "\(p.currentStreak) hari", icon: "flame.fill", tint: .orange)
            statTile(title: "Rekor harian", value: "\(p.highestStreak) hari", icon: "trophy.fill", tint: AdibasaTheme.gold)
            statTile(title: "Total bintang", value: "\(p.totalStars)", icon: "star.fill", tint: AdibasaTheme.gold)
            statTile(title: "Kata yang dipelajari", value: "\(p.learnedWords.count) kata", icon: "book.closed.fill", tint: AdibasaTheme.brandGreen)
        }
    }

    private func statTile(title: String, value: String, icon: String, tint: Color) -> some View {
        AdibasaCard(padding: 14, cornerRadius: 18) {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: icon)
                    .font(.title3)
                    .foregroundStyle(tint)
                Text(value)
                    .font(AdibasaTheme.heading)
                    .foregroundStyle(AdibasaTheme.brandBrown)
                Text(title)
                    .font(.caption)
                    .foregroundStyle(AdibasaTheme.secondaryInk)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - Local AI Manager Entry

    private var localAICard: some View {
        NavigationLink {
            ModelManagerView()
        } label: {
            AdibasaCard(padding: 16) {
                HStack(spacing: 14) {
                    Image(systemName: "bubble.left.and.text.bubble.right.fill")
                        .font(.title2)
                        .foregroundStyle(AdibasaTheme.brandGreenDark)

                    VStack(alignment: .leading, spacing: 3) {
                        Text("Pengaturan obrolan")
                            .font(AdibasaTheme.subheading)
                            .foregroundStyle(AdibasaTheme.brandBrown)
                        Text(modelStatusSubtitle)
                            .font(.caption)
                            .foregroundStyle(AdibasaTheme.secondaryInk)
                    }

                    Spacer()

                    Image(systemName: "chevron.right")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AdibasaTheme.secondaryInk)
                }
            }
        }
        .buttonStyle(.plain)
    }

    private var modelStatusSubtitle: String {
        switch appState.modelManager.state {
        case .ready:
            return "Siap untuk ngobrol tanpa internet"
        case .downloading(let progress, _, _):
            return "Mengunduh \(Int(progress * 100))%..."
        case .paused(let progress, _, _):
            return "Unduhan dijeda (\(Int(progress * 100))%)"
        case .verifying(let progress):
            return "Menyiapkan obrolan (\(Int(progress * 100))%)..."
        case .notInstalled:
            return "Unduh untuk ngobrol tanpa internet"
        case .failed:
            return "Unduhan terhenti. Coba lagi."
        }
    }

    // MARK: - Optional Cloud Sync

    private var accountSyncCard: some View {
        AdibasaCard(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label("Cadangan progres", systemImage: "icloud.and.arrow.up")
                        .font(AdibasaTheme.subheading)
                        .foregroundStyle(AdibasaTheme.brandBrown)
                    Spacer()
                    if appState.isSyncingAccount {
                        ProgressView().controlSize(.small)
                    }
                }

                if appState.isSignedIn {
                    if appState.isSyncingAccount {
                        Text("Menyinkronkan progres…")
                    } else if appState.syncErrorMessage != nil {
                        Label("Progres belum tersinkron. Coba lagi.", systemImage: "exclamationmark.circle")
                            .foregroundStyle(AdibasaTheme.destructiveText)
                    } else {
                        Text("Akun terhubung. Kamu bisa menyinkronkan progres di perangkat lain.")
                            .font(.subheadline)
                            .foregroundStyle(AdibasaTheme.secondaryInk)
                    }

                    adaptiveRow {
                        Button("Sinkronkan") {
                            Task { await appState.syncSignedInUser() }
                        }
                        .buttonStyle(AdibasaSecondaryButtonStyle())

                        Button("Keluar") {
                            showingSignOutAlert = true
                        }
                        .buttonStyle(AdibasaSecondaryButtonStyle())
                    }
                    .disabled(appState.isSyncingAccount)
                } else {
                    Text("Progres tersimpan di iPhone ini. Masuk untuk melanjutkan belajar di perangkat lain.")
                        .font(.caption)
                        .foregroundStyle(AdibasaTheme.secondaryInk)

                    Button {
                        showingAuthSheet = true
                    } label: {
                        Label("Masuk atau daftar", systemImage: "person.badge.key.fill")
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
                        .font(.body.weight(.medium))
                        .foregroundStyle(AdibasaTheme.brandBrown)
                }
                .tint(AdibasaTheme.brandGreen)

                Divider()

                HStack {
                    Text("Versi Aplikasi")
                        .font(.subheadline)
                        .foregroundStyle(AdibasaTheme.secondaryInk)
                    Spacer()
                    Text("Versi \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "2.0")")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(AdibasaTheme.secondaryInk)
                }
            }
        }
    }
}
