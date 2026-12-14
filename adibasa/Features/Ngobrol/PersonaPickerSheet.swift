import SwiftUI

struct PersonaPickerSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                AdibasaTheme.surfaceCream.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Latihan bahasa Jawa dengan teman AI dari Surabaya dan Sidoarjo.")
                            .font(.subheadline)
                            .foregroundStyle(AdibasaTheme.secondaryInk)
                            .padding(.horizontal, 4)

                        ForEach(appState.personaStore.allOptions) { persona in
                            personaRow(persona)
                        }
                    }
                    .padding(16)
                }
            }
            .navigationTitle("Pilih teman ngobrol")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Tutup") { dismiss() }
                        .foregroundStyle(AdibasaTheme.brandBrown)
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    private func personaRow(_ persona: ArekanPersona) -> some View {
        let isSelected = appState.personaStore.selectedPersonaId == persona.id
        let messageCount = appState.chatStore.messages(for: persona.id).count
        let vibe = appState.personaStore.vibeBadge(for: persona)

        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 14))
        return Button {
            Haptics.medium()
            appState.personaStore.selectPersona(persona)
            dismiss()
        } label: {
            AdibasaCard(padding: 16) {
                layout {
                    RivePersonaAvatar(
                        persona: persona,
                        state: isSelected ? .happy : .idle,
                        size: 58
                    )

                    VStack(alignment: .leading, spacing: 6) {
                        layout {
                            Text(persona.name)
                                .font(AdibasaTheme.word)
                                .foregroundStyle(AdibasaTheme.brandBrown)

                            Text("\(persona.age) thn")
                                .font(.caption)
                                .foregroundStyle(AdibasaTheme.secondaryInk)

                            Spacer()

                            if isSelected {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.title3)
                                    .foregroundStyle(AdibasaTheme.brandGreen)
                            } else if messageCount > 0 {
                                Text("\(messageCount) pesan")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(AdibasaTheme.brandGreenDark)
                            }
                        }

                        layout {
                            AdibasaTagPill(text: vibe, tint: AdibasaTheme.brandGreen)
                            Text(persona.origin)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(AdibasaTheme.secondaryInk)
                        }

                        Text(persona.role.prefix(1).uppercased() + persona.role.dropFirst())
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.88))
                            .multilineTextAlignment(.leading)

                        Text(persona.interests)
                            .font(.caption)
                            .foregroundStyle(AdibasaTheme.secondaryInk)
                            .multilineTextAlignment(.leading)
                    }
                }
            }
            .overlay(
                RoundedRectangle(cornerRadius: AdibasaTheme.cardRadius, style: .continuous)
                    .strokeBorder(isSelected ? AdibasaTheme.brandGreen : .clear, lineWidth: 2)
            )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
