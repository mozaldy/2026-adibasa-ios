import SwiftUI

struct PersonaPickerSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    @State private var searchText = ""
    @State private var cityFilter = "Semua"

    private let cities = ["Semua", "Surabaya", "Sidoarjo"]

    private var filteredPersonas: [ArekanPersona] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return appState.personaStore.personas.filter { persona in
            let matchesCity: Bool
            switch cityFilter {
            case "Surabaya":
                matchesCity = persona.origin.lowercased().contains("surabaya")
            case "Sidoarjo":
                matchesCity = persona.origin.lowercased().contains("sidoarjo")
            default:
                matchesCity = true
            }
            guard matchesCity else { return false }
            guard !query.isEmpty else { return true }
            return persona.name.lowercased().contains(query)
                || persona.origin.lowercased().contains(query)
                || persona.role.lowercased().contains(query)
                || persona.interests.lowercased().contains(query)
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AdibasaTheme.surfaceCream.ignoresSafeArea()

                ScrollView {
                    LazyVStack(spacing: 12) {
                        // City filter pills
                        HStack(spacing: 8) {
                            ForEach(cities, id: \.self) { city in
                                Button {
                                    Haptics.light()
                                    cityFilter = city
                                } label: {
                                    Text(city)
                                        .font(AdibasaTheme.label(13))
                                        .foregroundStyle(cityFilter == city ? .white : AdibasaTheme.brandBrown)
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 8)
                                        .background(
                                            Capsule(style: .continuous)
                                                .fill(cityFilter == city ? AdibasaTheme.brandGreen : AdibasaTheme.surfaceCard)
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                            Spacer()
                        }
                        .padding(.bottom, 4)

                        // Default Adibasa option
                        if searchText.isEmpty && cityFilter == "Semua" {
                            personaRow(.defaultAdibasa)
                        }

                        ForEach(filteredPersonas) { persona in
                            personaRow(persona)
                        }
                    }
                    .padding(16)
                }
            }
            .navigationTitle("Pilih Kanca Ngobrol")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $searchText, prompt: "Cari nama, daerah, utawa hobi...")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Tutup") { dismiss() }
                        .foregroundStyle(AdibasaTheme.brandBrown)
                }
            }
        }
    }

    private func personaRow(_ persona: ArekanPersona) -> some View {
        let isSelected = appState.personaStore.selectedPersonaId == persona.id
        let messageCount = appState.chatStore.messages(for: persona.id).count

        return Button {
            Haptics.medium()
            appState.personaStore.selectPersona(persona)
            dismiss()
        } label: {
            AdibasaCard(padding: 14) {
                HStack(alignment: .top, spacing: 12) {
                    PersonaAvatarBadge(
                        name: persona.name,
                        accentHex: persona.accentHex,
                        size: 48
                    )

                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(persona.name)
                                .font(AdibasaTheme.subheading(16))
                                .foregroundStyle(AdibasaTheme.brandBrown)

                            if !persona.isDefaultAdibasa {
                                Text("\(persona.age) thn")
                                    .font(.caption)
                                    .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.6))
                            }

                            Spacer()

                            if isSelected {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(AdibasaTheme.brandGreen)
                            } else if messageCount > 0 {
                                Text("\(messageCount) pesen")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(AdibasaTheme.brandGreenDark)
                            }
                        }

                        Text(persona.origin)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AdibasaTheme.brandGreenDark)

                        Text(persona.role.prefix(1).uppercased() + persona.role.dropFirst())
                            .font(AdibasaTheme.bodyMedium(13.5))
                            .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.85))
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)

                        Text(persona.interests)
                            .font(.caption)
                            .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.6))
                            .lineLimit(1)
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
