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
        @Bindable var state = appState
        NavigationStack {
            ZStack {
                AdibasaTheme.surfaceCream.ignoresSafeArea()

                ChatSessionView(persona: activePersona)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Button {
                        Haptics.light()
                        showingPersonaPicker = true
                    } label: {
                        VStack(spacing: 1) {
                            HStack(spacing: 4) {
                                Text(activePersona.name)
                                    .font(AdibasaTheme.subheading)
                                    .foregroundStyle(AdibasaTheme.brandBrown)
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(AdibasaTheme.secondaryInk)
                            }
                            Text("Teman latihan AI")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(AdibasaTheme.secondaryInk)
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 8)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Ganti teman ngobrol")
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
                    .accessibilityLabel("Tentang kamu")
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button("Latihan percakapan (offline)", systemImage: "text.bubble") {
                            let ctx = appState.learningCourse.learnerChatContext(for: appState.currentUser.progress)
                            let targetId = ctx.weakSenseIds.first
                                ?? appState.learningCourse.units[appState.learningCourse.currentUnit(appState.currentUser.progress)].requiredSenseIds.first
                                ?? "ar.greeting.piye_kabare"
                            appState.guidedPractice = GuidedPracticeRequest(
                                senseId: targetId,
                                partnerPersonaId: ctx.partnerPersonaId,
                                source: .guidedNgobrol
                            )
                        }
                        Button("Latihan di kafe", systemImage: "cup.and.saucer") {
                            appState.cafePractice = .notYet
                        }
                        Divider()
                        Button {
                            showingPersonaPicker = true
                        } label: {
                            Label("Ganti teman ngobrol", systemImage: "person.2")
                        }

                        Button {
                            showingMemorySheet = true
                        } label: {
                            Label("Tentang kamu (\(appState.chatStore.userFacts.count) catatan)", systemImage: "brain.head.profile")
                        }

                        Button {
                            showingModelSheet = true
                        } label: {
                            Label("Pengaturan obrolan", systemImage: "slider.horizontal.3")
                        }

                        Divider()

                        Button(role: .destructive) {
                            showingResetAlert = true
                        } label: {
                            Label("Hapus riwayat obrolan", systemImage: "trash")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .foregroundStyle(AdibasaTheme.brandBrown)
                    }
                }
            }
            .fullScreenCover(item: $state.cafePractice) { goal in
                ChallengeRunnerView(
                    lesson: CafeLesson.practiceLesson(goal),
                    practiceOnly: true,
                    evidenceSource: .guidedNgobrol
                )
            }
            .fullScreenCover(item: $state.guidedPractice) { request in
                GuidedPracticeSheet(request: request)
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
            .alert("Hapus riwayat dengan \(activePersona.name)?", isPresented: $showingResetAlert) {
                Button("Batal", role: .cancel) {}
                Button("Hapus riwayat", role: .destructive) {
                    appState.chatStore.clearConversation(for: activePersona.id)
                    Haptics.medium()
                }
            } message: {
                Text("Catatan di “Tentang kamu” tetap tersimpan.")
            }
        }
    }
}
