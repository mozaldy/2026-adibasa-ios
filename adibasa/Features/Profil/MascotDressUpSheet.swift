import SwiftUI

struct MascotDressUpSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    enum Category: String, CaseIterable, Identifiable {
        case karakter = "Karakter"
        case baju = "Baju"
        case celana = "Celana"
        case sepatu = "Sepatu"

        var id: String { rawValue }
    }

    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var selectedCategory: Category = .karakter
    @State private var draftCharacter: PersonaCharacter = .adi
    @State private var draftOutfit: MascotOutfit = .default
    @State private var previewState: RiveCharacterState = .happy
    @State private var reactionTask: Task<Void, Never>?
    @State private var tapCount = 0

    var body: some View {
        NavigationStack {
            ZStack {
                AdibasaTheme.surfaceCream.ignoresSafeArea()

                ScrollView {
                    // Live interactive mascot stage
                    mascotStage
                        .padding(.horizontal, 16)
                        .padding(.top, 8)
                        .padding(.bottom, 12)

                    Button {
                        Haptics.light()
                        randomizeOutfit()
                    } label: {
                        Label("Acak", systemImage: "dice")
                    }
                    .buttonStyle(.bordered)
                    .padding(.bottom, 8)

                    // Segmented Category Picker
                    Picker("Kategori", selection: $selectedCategory) {
                        ForEach(Category.allCases) { category in
                            Text(category.rawValue).tag(category)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 12)

                    // Category Controls
                    VStack(spacing: 16) {
                        switch selectedCategory {
                        case .karakter:
                            karakterSection
                        case .baju:
                            bajuSection
                        case .celana:
                            celanaSection
                        case .sepatu:
                            sepatuSection
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 24)
                }
            }
            .navigationTitle("Ubah karakter")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Batal") { dismiss() }
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button("Simpan") {
                        Haptics.success()
                        appState.updateMascotWardrobe(mascot: draftCharacter, outfit: draftOutfit)
                        dismiss()
                    }
                    .font(.headline)
                    .foregroundStyle(AdibasaTheme.brandGreen)
                }
            }
            .onAppear {
                draftCharacter = appState.currentUser.personaCharacter
                draftOutfit = appState.currentUser.mascotOutfit
            }
            .onDisappear {
                reactionTask?.cancel()
            }
        }
    }

    // MARK: - Live Mascot Preview Stage

    private var mascotStage: some View {
        AdibasaCard(padding: 14) {
            VStack(spacing: 6) {
                Button {
                    triggerMascotReaction()
                } label: {
                    ZStack {
                        RadialGradient(
                            colors: [
                                AdibasaTheme.brandGreen.opacity(0.16),
                                AdibasaTheme.surfaceCream.opacity(0.25),
                                .clear,
                            ],
                            center: .center,
                            startRadius: 12,
                            endRadius: 110
                        )
                        .frame(height: 196)

                        RiveMascotView(
                            character: draftCharacter,
                            outfit: draftOutfit,
                            state: previewState,
                            framing: .fullBody
                        )
                        .frame(width: 196, height: 196)
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Pratinjau \(draftCharacter.displayName), ketuk untuk melihat reaksi")

                HStack(spacing: 8) {
                    Text(draftCharacter.displayName)
                        .font(AdibasaTheme.word)
                        .foregroundStyle(AdibasaTheme.brandBrown)

                    AdibasaTagPill(
                        text: draftOutfit.bajuStyle == .tanpaBaju ? draftCharacter.tagline : draftOutfit.bajuStyle.displayName,
                        icon: "sparkles",
                        tint: AdibasaTheme.brandGreen
                    )
                }

                Text("Ketuk karakter untuk melihat ekspresinya")
                    .font(.caption2)
                    .foregroundStyle(AdibasaTheme.secondaryInk)
            }
        }
    }

    // MARK: - Karakter Tab

    private var karakterSection: some View {
        VStack(spacing: 12) {
            ForEach(PersonaCharacter.allCases) { mascot in
                let isSelected = draftCharacter == mascot
                Button {
                    Haptics.medium()
                    draftCharacter = mascot
                    triggerQuickSmile()
                } label: {
                    AdibasaCard(padding: 14) {
                        HStack(spacing: 14) {
                            ZStack {
                                Circle().fill(AdibasaTheme.surfaceCream)
                                RiveMascotView(
                                    character: mascot,
                                    outfit: draftOutfit,
                                    state: isSelected ? .happy : .idle,
                                    framing: .bust
                                )
                                .clipShape(Circle())
                            }
                            .frame(width: 58, height: 58)

                            VStack(alignment: .leading, spacing: 3) {
                                Text(mascot.displayName)
                                    .font(AdibasaTheme.word)
                                    .foregroundStyle(AdibasaTheme.brandBrown)
                                Text(mascot.tagline)
                                    .font(.subheadline)
                                    .foregroundStyle(AdibasaTheme.secondaryInk)
                            }

                            Spacer()

                            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                .font(.title3)
                                .foregroundStyle(isSelected ? AdibasaTheme.brandGreen : AdibasaTheme.outlineTan)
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
    }

    // MARK: - Baju Tab

    private var bajuSection: some View {
        VStack(spacing: 14) {
            stylePickerCard(
                title: "Model Baju",
                items: BajuStyle.allCases,
                selected: draftOutfit.bajuStyle,
                label: \.displayName
            ) { chosen in
                Haptics.light()
                draftOutfit.bajuStyle = chosen
                triggerQuickSmile()
            }

            if draftOutfit.bajuStyle != .tanpaBaju {
                colorPickerCard(
                    title: "Warna Baju",
                    swatches: MascotColorSwatch.bajuSwatches,
                    selectedHex: $draftOutfit.bajuColorHex
                )
            }
        }
    }

    // MARK: - Celana Tab

    private var celanaSection: some View {
        VStack(spacing: 14) {
            stylePickerCard(
                title: "Model Celana & Sarung",
                items: CelanaStyle.allCases,
                selected: draftOutfit.celanaStyle,
                label: \.displayName
            ) { chosen in
                Haptics.light()
                draftOutfit.celanaStyle = chosen
                triggerQuickSmile()
            }

            if draftOutfit.celanaStyle != .tanpaCelana {
                colorPickerCard(
                    title: "Warna Celana",
                    swatches: MascotColorSwatch.celanaSwatches,
                    selectedHex: $draftOutfit.celanaColorHex
                )
            }
        }
    }

    // MARK: - Sepatu Tab

    private var sepatuSection: some View {
        VStack(spacing: 14) {
            stylePickerCard(
                title: "Model Alas Kaki",
                items: SepatuStyle.allCases,
                selected: draftOutfit.sepatuStyle,
                label: \.displayName
            ) { chosen in
                Haptics.light()
                draftOutfit.sepatuStyle = chosen
                triggerQuickSmile()
            }

            if draftOutfit.sepatuStyle != .tanpaSepatu {
                colorPickerCard(
                    title: "Warna Sepatu",
                    swatches: MascotColorSwatch.sepatuSwatches,
                    selectedHex: $draftOutfit.sepatuColorHex
                )
            }
        }
    }

    // MARK: - Reusable Style & Color Cards

    private func stylePickerCard<T: Identifiable & Equatable>(
        title: String,
        items: [T],
        selected: T,
        label: KeyPath<T, String>,
        onSelect: @escaping (T) -> Void
    ) -> some View {
        AdibasaCard(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                Text(title)
                    .font(AdibasaTheme.subheading)
                    .foregroundStyle(AdibasaTheme.brandBrown)

                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: typeSize.isAccessibilitySize ? 1 : 2), spacing: 10) {
                    ForEach(items) { item in
                        let isSelected = item == selected
                        Button {
                            onSelect(item)
                        } label: {
                            Text(item[keyPath: label])
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(isSelected ? AdibasaTheme.onAction : AdibasaTheme.brandBrown)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .padding(.horizontal, 10)
                                .background(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .fill(isSelected ? AdibasaTheme.brandGreen : AdibasaTheme.surfaceCream.opacity(0.75))
                                )
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                    }
                }
            }
        }
    }

    private func colorPickerCard(
        title: String,
        swatches: [MascotColorSwatch],
        selectedHex: Binding<String>
    ) -> some View {
        AdibasaCard(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(title)
                        .font(AdibasaTheme.subheading)
                        .foregroundStyle(AdibasaTheme.brandBrown)
                    Spacer()
                    ColorPicker(
                        "Warna Bebas",
                        selection: Binding(
                            get: { MascotColorHex.swiftUIColor(from: selectedHex.wrappedValue) },
                            set: { selectedHex.wrappedValue = MascotColorHex.hex(from: $0) }
                        ),
                        supportsOpacity: false
                    )
                    .labelsHidden()
                    .accessibilityLabel("Pilih warna bebas")
                }

                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 12) {
                    ForEach(swatches) { swatch in
                        let isSelected = selectedHex.wrappedValue.caseInsensitiveCompare(swatch.hex) == .orderedSame
                        Button {
                            Haptics.light()
                            selectedHex.wrappedValue = swatch.hex
                        } label: {
                            VStack(spacing: 5) {
                                ZStack {
                                    Circle()
                                        .fill(MascotColorHex.swiftUIColor(from: swatch.hex))
                                        .frame(width: 38, height: 38)
                                        .overlay(
                                            Circle()
                                                .strokeBorder(AdibasaTheme.outlineTan.opacity(0.5), lineWidth: 1)
                                        )
                                    if isSelected {
                                        Circle()
                                            .strokeBorder(AdibasaTheme.brandGreen, lineWidth: 3)
                                            .frame(width: 46, height: 46)
                                    }
                                }
                                Text(swatch.name)
                                    .font(.caption2.weight(isSelected ? .bold : .medium))
                                    .foregroundStyle(isSelected ? AdibasaTheme.brandBrown : AdibasaTheme.secondaryInk)
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                    }
                }
            }
        }
    }

    // MARK: - Live Reactions & Randomizer

    private func triggerMascotReaction() {
        Haptics.medium()
        tapCount += 1
        let reactions: [RiveCharacterState] = [
            RiveCharacterState(emotion: .laugh),
            RiveCharacterState(isTalking: true, emotion: .happy),
            RiveCharacterState(isThinking: true, emotion: .curious),
            RiveCharacterState(emotion: .surprised),
        ]
        previewState = reactions[tapCount % reactions.count]

        reactionTask?.cancel()
        reactionTask = Task {
            try? await Task.sleep(for: .seconds(2.2))
            guard !Task.isCancelled else { return }
            previewState = .happy
        }
    }

    private func triggerQuickSmile() {
        previewState = RiveCharacterState(emotion: .laugh)
        reactionTask?.cancel()
        reactionTask = Task {
            try? await Task.sleep(for: .seconds(1.2))
            guard !Task.isCancelled else { return }
            previewState = .happy
        }
    }

    private func randomizeOutfit() {
        draftOutfit = MascotOutfit(
            bajuStyle: [.kaosPolos, .kemejaBatik, .jerseySuroboyo].randomElement() ?? .kemejaBatik,
            bajuColorHex: MascotColorSwatch.bajuSwatches.randomElement()?.hex ?? MascotColorSwatch.merah.hex,
            celanaStyle: [.celanaSantai, .sarungJawa].randomElement() ?? .celanaSantai,
            celanaColorHex: MascotColorSwatch.celanaSwatches.randomElement()?.hex ?? MascotColorSwatch.hitam.hex,
            sepatuStyle: [.sneakers, .sandalKulit].randomElement() ?? .sneakers,
            sepatuColorHex: MascotColorSwatch.sepatuSwatches.randomElement()?.hex ?? MascotColorSwatch.putih.hex
        )
        triggerQuickSmile()
    }
}
