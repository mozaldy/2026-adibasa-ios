import SwiftUI

struct PersonaPickerSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                AdibasaTheme.surfaceCream.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Pilih salah siji saka 4 kanca ngobrol Surabaya & Sidoarjo sing paling cocok karo gayamu.")
                            .font(AdibasaTheme.caption(13.5))
                            .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.72))
                            .padding(.horizontal, 4)

                        ForEach(appState.personaStore.allOptions) { persona in
                            personaRow(persona)
                        }
                    }
                    .padding(16)
                }
            }
            .navigationTitle("Pilih Kanca Ngobrol")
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

        return Button {
            Haptics.medium()
            appState.personaStore.selectPersona(persona)
            dismiss()
        } label: {
            AdibasaCard(padding: 16) {
                HStack(alignment: .top, spacing: 14) {
                    RivePersonaAvatar(
                        persona: persona,
                        state: isSelected ? .happy : .idle,
                        size: 58
                    )

                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 6) {
                            Text(persona.name)
                                .font(AdibasaTheme.heading(18))
                                .foregroundStyle(AdibasaTheme.brandBrown)

                            Text("\(persona.age) thn")
                                .font(.caption)
                                .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.6))

                            Spacer()

                            if isSelected {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.title3)
                                    .foregroundStyle(AdibasaTheme.brandGreen)
                            } else if messageCount > 0 {
                                Text("\(messageCount) pesen")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(AdibasaTheme.brandGreenDark)
                            }
                        }

                        HStack(spacing: 6) {
                            AdibasaTagPill(text: vibe, tint: AdibasaTheme.brandGreen)
                            Text(persona.origin)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.68))
                                .lineLimit(1)
                        }

                        Text(persona.role.prefix(1).uppercased() + persona.role.dropFirst())
                            .font(AdibasaTheme.bodyMedium(14))
                            .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.88))
                            .multilineTextAlignment(.leading)

                        Text(persona.interests)
                            .font(.caption)
                            .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.62))
                            .lineLimit(2)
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
    }
}
