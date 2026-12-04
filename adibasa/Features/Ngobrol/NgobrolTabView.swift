import SwiftUI

struct NgobrolTabView: View {
    @Environment(AppState.self) private var appState
    @State private var showingPersonaPicker = false
    @State private var showingMemorySheet = false
    @State private var showingResetAlert = false
    @State private var showingModelSheet = false

    private var activePersona: ArekanPersona {
        appState.personaStore.selectedPersona
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AdibasaTheme.surfaceCream.ignoresSafeArea()

                ChatSessionView(
                    persona: activePersona,
                    onOpenPersonaPicker: { showingPersonaPicker = true },
                    onOpenModelManager: { showingModelSheet = true }
                )
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Button {
                        Haptics.light()
                        showingPersonaPicker = true
                    } label: {
                        HStack(spacing: 8) {
                            PersonaAvatarBadge(
                                name: activePersona.name,
                                accentHex: activePersona.accentHex,
                                size: 30
                            )
                            VStack(alignment: .leading, spacing: 1) {
                                HStack(spacing: 4) {
                                    Text(activePersona.name)
                                        .font(AdibasaTheme.subheading(15))
                                        .foregroundStyle(AdibasaTheme.brandBrown)
                                    Image(systemName: "chevron.down")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.6))
                                }
                                Text(activePersona.origin)
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.65))
                                    .lineLimit(1)
                            }
                        }
                        .padding(.horizontal, 6)
                    }
                    .buttonStyle(.plain)
                }

                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        Haptics.light()
                        showingMemorySheet = true
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "person.text.rectangle")
                            if !appState.chatStore.userFacts.isEmpty {
                                Text("\(appState.chatStore.userFacts.count)")
                                    .font(.system(size: 11, weight: .bold, design: .rounded))
                            }
                        }
                        .foregroundStyle(AdibasaTheme.brandBrown)
                    }
                    .accessibilityLabel("Tentang Kamu")
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button {
                            showingPersonaPicker = true
                        } label: {
                            Label("Ganti Kanca Ngobrol (24 Karakter)", systemImage: "person.2")
                        }

                        Button {
                            showingMemorySheet = true
                        } label: {
                            Label("Tentang Kamu (\(appState.chatStore.userFacts.count) fakta)", systemImage: "brain.head.profile")
                        }

                        Button {
                            showingModelSheet = true
                        } label: {
                            Label("Model AI Lokal (AdibasaLM v3)", systemImage: "cpu")
                        }

                        Divider()

                        Button(role: .destructive) {
                            showingResetAlert = true
                        } label: {
                            Label("Mulai Obrolan Baru", systemImage: "arrow.counterclockwise")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .foregroundStyle(AdibasaTheme.brandBrown)
                    }
                }
            }
            .sheet(isPresented: $showingPersonaPicker) {
                PersonaPickerSheet()
            }
            .sheet(isPresented: $showingMemorySheet) {
                UserMemorySheet()
            }
            .sheet(isPresented: $showingModelSheet) {
                NavigationStack {
                    ModelManagerView()
                        .toolbar {
                            ToolbarItem(placement: .topBarTrailing) {
                                Button("Tutup") { showingModelSheet = false }
                            }
                        }
                }
            }
            .alert("Mulai obrolan baru karo \(activePersona.name)?", isPresented: $showingResetAlert) {
                Button("Batal", role: .cancel) {}
                Button("Reset Obrolan", role: .destructive) {
                    appState.chatStore.clearConversation(for: activePersona.id)
                    Haptics.medium()
                }
            } message: {
                Text("Riwayat chat karo \(activePersona.name) bakal dibusak, nanging fakta \"Tentang Kamu\" tetep kesimpen.")
            }
        }
    }
}
