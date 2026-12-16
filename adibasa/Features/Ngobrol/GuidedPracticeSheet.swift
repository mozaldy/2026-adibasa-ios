import SwiftUI

/// Authored offline guided conversation practice inside Ngobrol.
/// Runs in its own temporary session so free-chat persona, draft, and history remain intact.
/// Uses the same deterministic local evaluator as Belajar and records real mastery evidence
/// without requiring any on-device model download.
struct GuidedPracticeSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    let request: GuidedPracticeRequest

    private enum Stage {
        case comprehension
        case production
        case completed(newlyMastered: Bool, unitUnlocked: Bool)
    }

    @State private var stage: Stage = .production
    @State private var selectedOption: String?
    @State private var compFeedback: String?
    @State private var compCorrect = false
    @State private var replyText = ""
    @State private var showHint = false
    @State private var showAccessibleChoices = false
    @State private var unknownReply = false
    @State private var reportedReply = false
    @State private var prodFeedback: String?
    @State private var prodCorrect = false
    @FocusState private var writing: Bool

    private var sense: VocabularySense? {
        VocabularyCatalog.sense(for: request.senseId)
    }

    private var card: GuidedPracticeCard? {
        sense?.practiceCard
    }

    private var unit: JourneyUnit? {
        appState.learningCourse.unit(containingSenseId: request.senseId)
    }

    private var partnerId: String {
        request.partnerPersonaId
    }

    private var partnerName: String {
        RiveCharacterAsset.from(personaId: partnerId)?.displayName ?? "Wulan"
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AdibasaTheme.surfaceCream.ignoresSafeArea()

                if let sense, let card {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 18) {
                            if let unit, unit.hasMasteryCatalog {
                                unitProgressStrip(unit: unit)
                            }

                            switch stage {
                            case .comprehension:
                                comprehensionView(sense: sense, card: card)
                            case .production:
                                productionView(sense: sense, card: card)
                            case .completed(let newlyMastered, let unitUnlocked):
                                completionView(sense: sense, newlyMastered: newlyMastered, unitUnlocked: unitUnlocked)
                            }
                        }
                        .padding(16)
                    }
                    .scrollDismissesKeyboard(.interactively)
                } else {
                    ContentUnavailableView(
                        "Latihan belum tersedia",
                        systemImage: "bubble.left.and.exclamationmark.bubble.right",
                        description: Text("Kosakata ini belum memiliki kartu latihan terarah offline.")
                    )
                }
            }
            .navigationTitle("Latih percakapan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Tutup") { dismiss() }
                        .accessibilityLabel("Kembali ke obrolan")
                }
            }
            .onAppear {
                let rec = appState.currentUser.progress.masteryRecord(for: request.senseId)
                if !rec.hasUnaidedComprehension {
                    stage = .comprehension
                } else {
                    stage = .production
                }
            }
        }
    }

    private func unitProgressStrip(unit: JourneyUnit) -> some View {
        let mastered = unit.masteredSenseIds(appState.currentUser.progress).count
        let total = unit.requiredSenseIds.count
        return AdibasaCard(padding: 12) {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("\(unit.title) · Bersama \(partnerName)")
                        .font(.caption.bold())
                        .foregroundStyle(AdibasaTheme.brandGreenDark)
                    Spacer()
                    Text("\(mastered)/\(total) dikuasai")
                        .font(.caption.bold().monospacedDigit())
                        .foregroundStyle(AdibasaTheme.secondaryInk)
                }
                ProgressView(value: Double(mastered), total: Double(max(1, total)))
                    .tint(AdibasaTheme.brandGreen)
            }
        }
    }

    // MARK: - Step 1: Fresh Comprehension Check

    private func comprehensionView(sense: VocabularySense, card: GuidedPracticeCard) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            DialogueSceneCard(
                personaId: unit?.guidePersonaId ?? partnerId,
                settingLabel: "Ngobrol · Pahami dulu",
                dialogueLine: card.comprehensionLine,
                translation: nil,
                showContextualCue: false,
                characterState: compFeedback == nil ? .happy : (compCorrect ? .celebrating : .curious)
            )

            Text(card.comprehensionQuestion)
                .font(AdibasaTheme.heading)
                .foregroundStyle(AdibasaTheme.brandBrown)

            VStack(spacing: 10) {
                ForEach(card.comprehensionOptions) { opt in
                    let isSelected = selectedOption == opt.text
                    Button {
                        guard compFeedback == nil else { return }
                        Haptics.light()
                        selectedOption = opt.text
                    } label: {
                        HStack {
                            Text(opt.text)
                                .font(.body.weight(.medium))
                                .foregroundStyle(AdibasaTheme.brandBrown)
                                .multilineTextAlignment(.leading)
                            Spacer()
                            Image(systemName: isSelected ? "circle.inset.filled" : "circle")
                                .foregroundStyle(isSelected ? AdibasaTheme.brandGreenDark : AdibasaTheme.secondaryInk)
                        }
                        .padding(14)
                        .background(
                            isSelected ? AdibasaTheme.brandGreen.opacity(0.14) : AdibasaTheme.surfaceCard,
                            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                        )
                        .overlay {
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(isSelected ? AdibasaTheme.brandGreenDark : AdibasaTheme.outlineTan.opacity(0.45), lineWidth: isSelected ? 2 : 1)
                        }
                    }
                    .buttonStyle(.plain)
                    .disabled(compFeedback != nil)
                }
            }

            if let compFeedback {
                Text(compFeedback)
                    .font(.body.weight(.medium))
                    .foregroundStyle(compCorrect ? AdibasaTheme.successText : AdibasaTheme.destructiveText)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        compCorrect ? AdibasaTheme.successBackground : AdibasaTheme.destructiveBg,
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                    )

                Button("Lanjut pakai sendiri") {
                    stage = .production
                }
                .buttonStyle(AdibasaPrimaryButtonStyle())
            } else {
                Button("Periksa jawaban") {
                    guard let chosen = card.comprehensionOptions.first(where: { $0.text == selectedOption }) else { return }
                    compCorrect = chosen.correct
                    let event = LearningEvidenceEvent(
                        senseId: sense.id,
                        activityId: "guided_comp_\(sense.id)",
                        contextId: card.comprehensionContextId,
                        skill: .unaidedComprehension,
                        firstAttemptCorrect: chosen.correct,
                        hintUsed: false,
                        lookupUsed: false,
                        visualCueRevealed: false,
                        source: request.source
                    )
                    appState.recordLearningEvidence(event)
                    if chosen.correct {
                        appState.soundManager.playCorrect()
                        compFeedback = "Tepat! Sekarang coba pakai sendiri bersama \(partnerName)."
                    } else {
                        appState.soundManager.playWrong()
                        let right = card.comprehensionOptions.first(where: { $0.correct })?.text ?? sense.glossIndonesian
                        compFeedback = "Arti yang tepat: \(right). \(card.fallbackExplanation)"
                    }
                }
                .buttonStyle(AdibasaPrimaryButtonStyle())
                .disabled(selectedOption == nil)
            }
        }
    }

    // MARK: - Step 2: Fresh Production Check

    private func productionView(sense: VocabularySense, card: GuidedPracticeCard) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            DialogueSceneCard(
                personaId: partnerId,
                settingLabel: card.settingLabel,
                dialogueLine: card.partnerLine,
                translation: nil,
                showContextualCue: false,
                characterState: prodFeedback == nil ? (writing ? RiveCharacterState(isListening: true, emotion: .happy) : .happy) : (prodCorrect ? .celebrating : .curious),
                compact: writing
            )

            Text(card.goalIndonesian)
                .font(writing ? .headline : AdibasaTheme.heading)
                .foregroundStyle(AdibasaTheme.brandBrown)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 8) {
                TextField("Balas \(partnerName)…", text: $replyText)
                    .focused($writing)
                    .autocorrectionDisabled()
                    .submitLabel(.send)
                    .onSubmit { submitProduction(sense: sense, card: card) }
                    .onChange(of: replyText) {
                        unknownReply = false
                        reportedReply = false
                    }
                    .disabled(prodFeedback != nil)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .background(AdibasaTheme.surfaceCard, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(writing ? AdibasaTheme.brandGreen : AdibasaTheme.outlineTan)
                    }
                    .accessibilityIdentifier("guided.reply")

                if writing {
                    Button("Sembunyikan papan ketik", systemImage: "keyboard.chevron.compact.down") {
                        writing = false
                    }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                    .controlSize(.large)
                }
            }

            if unknownReply {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Jawaban belum dikenali. Coba pakai kata kunci yang dipelajari, atau laporkan bila jawabanmu benar.")
                        .font(.subheadline)
                        .foregroundStyle(AdibasaTheme.secondaryInk)
                    if reportedReply {
                        Label("Dicatat untuk ditinjau penutur asli.", systemImage: "checkmark.circle")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(AdibasaTheme.brandGreenDark)
                    } else {
                        Button("Laporkan jawaban saya benar") {
                            appState.recordUnrecognizedReply(senseId: sense.id, activityId: card.contextId, replyText: replyText)
                            reportedReply = true
                            Haptics.light()
                        }
                        .font(.caption.bold())
                        .foregroundStyle(AdibasaTheme.brandGreenDark)
                    }
                }
            }

            if !card.accessibleReplyChoices.isEmpty && prodFeedback == nil {
                if showAccessibleChoices {
                    HStack(spacing: 8) {
                        ForEach(card.accessibleReplyChoices, id: \.self) { choice in
                            Button(choice) {
                                writing = false
                                replyText = choice
                            }
                            .buttonStyle(AdibasaSecondaryButtonStyle())
                        }
                    }
                } else {
                    Button("Pakai pilihan ketuk (aksesibel)") {
                        writing = false
                        showAccessibleChoices = true
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AdibasaTheme.brandGreenDark)
                    .frame(minHeight: 44)
                }
            }

            if showHint {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Contoh jawaban · \(card.exampleReply)")
                        .font(.headline)
                    if !card.hint.isEmpty {
                        Text(card.hint)
                            .font(.subheadline)
                            .foregroundStyle(AdibasaTheme.secondaryInk)
                    }
                }
                .foregroundStyle(AdibasaTheme.brandBrown)
            } else if prodFeedback == nil {
                Button("Lihat contoh jawaban") {
                    writing = false
                    showHint = true
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AdibasaTheme.brandBrown)
                .frame(minHeight: 44)
            }

            if let prodFeedback {
                Text(prodFeedback)
                    .font(.body.weight(.medium))
                    .foregroundStyle(prodCorrect ? AdibasaTheme.successText : AdibasaTheme.destructiveText)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        prodCorrect ? AdibasaTheme.successBackground : AdibasaTheme.destructiveBg,
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                    )

                Button("Selesai") { dismiss() }
                    .buttonStyle(AdibasaPrimaryButtonStyle())
            } else {
                Button("Kirim balasan") {
                    submitProduction(sense: sense, card: card)
                }
                .buttonStyle(AdibasaPrimaryButtonStyle())
                .disabled(replyText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
    }

    private func submitProduction(sense: VocabularySense, card: GuidedPracticeCard) {
        writing = false
        let evaluation = VocabularyCatalog.evaluateReply(replyText, for: sense)

        let wasMastered = appState.currentUser.progress.isSenseMastered(sense.id)
        let prevUnlockedCount = appState.learningCourse.units.indices.count {
            appState.learningCourse.accessDecision(forUnitAt: $0, progress: appState.currentUser.progress).isUnlocked
        }

        switch evaluation {
        case .matched:
            appState.soundManager.playCorrect()
            let event = LearningEvidenceEvent(
                senseId: sense.id,
                activityId: "guided_prod_\(sense.id)",
                contextId: card.contextId,
                skill: .unaidedProduction,
                firstAttemptCorrect: true,
                hintUsed: showHint,
                lookupUsed: false,
                visualCueRevealed: false,
                source: request.source
            )
            let updated = appState.recordLearningEvidence(event)
            let nowMastered = updated.isSenseMastered(sense.id)
            let nowUnlockedCount = appState.learningCourse.units.indices.count {
                appState.learningCourse.accessDecision(forUnitAt: $0, progress: updated).isUnlocked
            }
            prodCorrect = true
            if !showHint {
                stage = .completed(
                    newlyMastered: !wasMastered && nowMastered,
                    unitUnlocked: nowUnlockedCount > prevUnlockedCount
                )
            } else {
                prodFeedback = "Berhasil dengan bantuan. \(card.fallbackExplanation) Coba lagi nanti tanpa petunjuk untuk menguasainya."
            }

        case .knownContrast(let explanation):
            appState.soundManager.playWrong()
            let event = LearningEvidenceEvent(
                senseId: sense.id,
                activityId: "guided_prod_\(sense.id)",
                contextId: card.contextId,
                skill: .unaidedProduction,
                firstAttemptCorrect: false,
                hintUsed: showHint,
                lookupUsed: false,
                visualCueRevealed: false,
                source: request.source
            )
            appState.recordLearningEvidence(event)
            prodCorrect = false
            prodFeedback = explanation

        case .unrecognized:
            unknownReply = true
            AccessibilityNotification.Announcement("Jawaban belum dikenali. Coba lagi.").post()
        }
    }

    private func completionView(sense: VocabularySense, newlyMastered: Bool, unitUnlocked: Bool) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            DialogueSceneCard(
                personaId: partnerId,
                settingLabel: "Ngobrol · Berhasil",
                dialogueLine: "Mantap! Kamu bisa memakai “\(sense.form)” sendiri.",
                translation: sense.glossIndonesian,
                showContextualCue: true,
                characterState: .celebrating
            )

            AdibasaCard(padding: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    if newlyMastered {
                        Label("Dikuasai!", systemImage: "checkmark.seal.fill")
                            .font(AdibasaTheme.heading)
                            .foregroundStyle(AdibasaTheme.successText)
                    } else {
                        Label("Latihan selesai", systemImage: "checkmark.circle.fill")
                            .font(AdibasaTheme.heading)
                            .foregroundStyle(AdibasaTheme.brandGreenDark)
                    }
                    if unitUnlocked {
                        Text("Semua kosakata inti unit ini sudah kamu kuasai. Unit berikutnya di tab Belajar sekarang terbuka!")
                            .font(.body.weight(.medium))
                            .foregroundStyle(AdibasaTheme.brandBrown)
                    } else {
                        Text("Progres kosakata tersimpan. Riwayat obrolan bebasmu tetap aman tanpa perubahan.")
                            .font(.subheadline)
                            .foregroundStyle(AdibasaTheme.secondaryInk)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            Button("Kembali ke obrolan") { dismiss() }
                .buttonStyle(AdibasaPrimaryButtonStyle())
        }
    }
}
