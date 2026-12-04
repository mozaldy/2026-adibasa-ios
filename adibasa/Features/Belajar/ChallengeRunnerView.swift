import SwiftUI

struct ChallengeRunnerView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    let lesson: Lesson

    @State private var currentIndex = 0
    @State private var correctCount = 0
    @State private var feedbackState: FeedbackState?
    @State private var completionOutcome: ProgressUpdateOutcome?
    @State private var startedAt = Date()

    // Per-challenge interactive state
    @State private var selectedOptionText: String?
    @State private var selectedOrderTokens: [IndexedToken] = []
    @State private var availableOrderTokens: [IndexedToken] = []
    @State private var matchedPairIDs: Set<String> = []
    @State private var selectedJawaCard: MatchingCard?
    @State private var selectedIndoCard: MatchingCard?
    @State private var shuffledIndoCards: [MatchingCard] = []
    @State private var matchingMistakes = 0

    enum FeedbackState: Equatable {
        case correct(detail: String)
        case wrong(detail: String)

        var isCorrect: Bool {
            if case .correct = self { return true }
            return false
        }
    }

    struct IndexedToken: Identifiable, Hashable {
        let id: Int
        let text: String
    }

    private var currentChallenge: Challenge? {
        guard lesson.challenges.indices.contains(currentIndex) else { return nil }
        return lesson.challenges[currentIndex]
    }

    private var progressFraction: Double {
        guard !lesson.challenges.isEmpty else { return 0 }
        return Double(currentIndex) / Double(lesson.challenges.count)
    }

    var body: some View {
        ZStack {
            AdibasaTheme.surfaceCream.ignoresSafeArea()

            if let outcome = completionOutcome {
                LevelCompleteView(
                    lessonTitle: lesson.title,
                    earnedStars: ProgressCalculator.starsForAccuracy(
                        correctCount: correctCount,
                        totalCount: lesson.challenges.count
                    ),
                    starsDelta: outcome.starsDelta,
                    correctCount: correctCount,
                    totalCount: lesson.challenges.count,
                    durationSeconds: max(1, Int(Date().timeIntervalSince(startedAt))),
                    currentStreak: outcome.updatedProgress.currentStreak,
                    learnedWords: outcome.newWordsAdded,
                    onFinish: { dismiss() }
                )
            } else if let challenge = currentChallenge {
                VStack(spacing: 0) {
                    // Header with Close + Progress Bar
                    HStack(spacing: 12) {
                        Button {
                            dismiss()
                        } label: {
                            Image(systemName: "xmark")
                                .font(.body.weight(.bold))
                                .foregroundStyle(AdibasaTheme.brandBrown)
                                .frame(width: 36, height: 36)
                                .background(Circle().fill(AdibasaTheme.surfaceCard))
                        }

                        ProgressView(value: progressFraction)
                            .tint(AdibasaTheme.brandGreen)

                        Text("\(currentIndex + 1)/\(lesson.challenges.count)")
                            .font(.caption.monospacedDigit().weight(.bold))
                            .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.75))
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)

                    ScrollView {
                        VStack(alignment: .leading, spacing: 20) {
                            VStack(alignment: .leading, spacing: 6) {
                                if !challenge.instruction.isEmpty {
                                    Text(challenge.instruction)
                                        .font(AdibasaTheme.caption(13))
                                        .foregroundStyle(AdibasaTheme.brandGreenDark)
                                }
                                Text(challenge.question)
                                    .font(AdibasaTheme.displayTitle(23))
                                    .foregroundStyle(AdibasaTheme.brandBrown)
                            }

                            switch challenge.payload {
                            case .multipleChoice(let options):
                                multipleChoiceBody(options: options)
                            case .ordering(_, let correctAnswers):
                                orderingBody(correctAnswers: correctAnswers)
                            case .matchingCards(let cards):
                                matchingCardsBody(cards: cards)
                            }
                        }
                        .padding(16)
                    }

                    // Bottom Action / Feedback Bar
                    bottomBar(for: challenge)
                }
            }
        }
        .onAppear {
            prepareChallengeState()
        }
    }

    // MARK: - Multiple Choice

    private func multipleChoiceBody(options: [ChallengeOption]) -> some View {
        VStack(spacing: 12) {
            ForEach(options) { option in
                let isSelected = selectedOptionText == option.text
                let borderColor: Color = {
                    if let feedbackState {
                        if option.correct { return AdibasaTheme.brandGreenDark }
                        if isSelected && !feedbackState.isCorrect { return AdibasaTheme.destructive }
                    }
                    return isSelected ? AdibasaTheme.brandGreen : AdibasaTheme.outlineTan.opacity(0.45)
                }()

                Button {
                    guard feedbackState == nil else { return }
                    Haptics.light()
                    selectedOptionText = option.text
                } label: {
                    HStack {
                        Text(option.text)
                            .font(AdibasaTheme.bodyMedium(16))
                            .foregroundStyle(AdibasaTheme.brandBrown)
                            .multilineTextAlignment(.leading)
                        Spacer()
                        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(isSelected ? AdibasaTheme.brandGreen : AdibasaTheme.outlineTan)
                    }
                    .padding(16)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(isSelected ? AdibasaTheme.brandGreen.opacity(0.12) : AdibasaTheme.surfaceCard)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(borderColor, lineWidth: isSelected ? 2 : 1)
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - Ordering

    private func orderingBody(correctAnswers: [String]) -> some View {
        VStack(alignment: .leading, spacing: 20) {
            // Answer tray
            AdibasaCard(padding: 14) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Susunan jawabanmu:")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.6))

                    if selectedOrderTokens.isEmpty {
                        Text("Ketuk tembung ing ngisor kanggo nyusun ukara...")
                            .font(AdibasaTheme.bodyMedium(14))
                            .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.45))
                            .padding(.vertical, 12)
                    } else {
                        WrappingTokenChips(tokens: selectedOrderTokens, isSelectedStyle: true) { token in
                            guard feedbackState == nil else { return }
                            Haptics.light()
                            selectedOrderTokens.removeAll { $0.id == token.id }
                            availableOrderTokens.append(token)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            // Word bank
            VStack(alignment: .leading, spacing: 8) {
                Text("Pilihan tembung:")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.6))

                WrappingTokenChips(tokens: availableOrderTokens, isSelectedStyle: false) { token in
                    guard feedbackState == nil else { return }
                    Haptics.light()
                    availableOrderTokens.removeAll { $0.id == token.id }
                    selectedOrderTokens.append(token)
                }
            }
        }
    }

    // MARK: - Matching Cards

    private func matchingCardsBody(cards: [MatchingCard]) -> some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 10) {
                Text("Basa Jawa")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(AdibasaTheme.brandGreenDark)
                ForEach(cards) { card in
                    matchingTile(
                        text: card.jawa,
                        isMatched: matchedPairIDs.contains(card.id),
                        isSelected: selectedJawaCard?.id == card.id
                    ) {
                        guard feedbackState == nil, !matchedPairIDs.contains(card.id) else { return }
                        Haptics.light()
                        selectedJawaCard = card
                        evaluateMatchingSelection(totalCards: cards.count)
                    }
                }
            }
            .frame(maxWidth: .infinity)

            VStack(spacing: 10) {
                Text("Indonesia")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(AdibasaTheme.brandGreenDark)
                ForEach(shuffledIndoCards) { card in
                    matchingTile(
                        text: card.indonesia,
                        isMatched: matchedPairIDs.contains(card.id),
                        isSelected: selectedIndoCard?.id == card.id
                    ) {
                        guard feedbackState == nil, !matchedPairIDs.contains(card.id) else { return }
                        Haptics.light()
                        selectedIndoCard = card
                        evaluateMatchingSelection(totalCards: cards.count)
                    }
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func matchingTile(
        text: String,
        isMatched: Bool,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(text)
                .font(AdibasaTheme.bodyMedium(14.5))
                .foregroundStyle(isMatched ? AdibasaTheme.successText : AdibasaTheme.brandBrown)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: 54)
                .padding(.horizontal, 10)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(
                            isMatched
                                ? AdibasaTheme.successBackground
                                : (isSelected ? AdibasaTheme.brandGreen.opacity(0.18) : AdibasaTheme.surfaceCard)
                        )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(
                            isMatched ? AdibasaTheme.brandGreenDark : (isSelected ? AdibasaTheme.brandGreen : AdibasaTheme.outlineTan.opacity(0.45)),
                            lineWidth: (isSelected || isMatched) ? 2 : 1
                        )
                )
        }
        .buttonStyle(.plain)
        .opacity(isMatched ? 0.65 : 1.0)
        .disabled(isMatched)
    }

    private func evaluateMatchingSelection(totalCards: Int) {
        guard let jawa = selectedJawaCard, let indo = selectedIndoCard else { return }
        if jawa.id == indo.id {
            matchedPairIDs.insert(jawa.id)
            selectedJawaCard = nil
            selectedIndoCard = nil
            appState.soundManager.playCorrect()

            if matchedPairIDs.count == totalCards {
                let wasClean = matchingMistakes <= 1
                if wasClean { correctCount += 1 }
                feedbackState = .correct(detail: "Mantap! Kabeh pasangan cocog.")
            }
        } else {
            matchingMistakes += 1
            appState.soundManager.playWrong()
            selectedJawaCard = nil
            selectedIndoCard = nil
        }
    }

    // MARK: - Bottom Bar

    @ViewBuilder
    private func bottomBar(for challenge: Challenge) -> some View {
        if let feedback = feedbackState {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    Image(systemName: feedback.isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .font(.title2)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(feedback.isCorrect ? "Bener, Rek!" : "Kurang pas")
                            .font(AdibasaTheme.subheading(17))
                        switch feedback {
                        case .correct(let detail), .wrong(let detail):
                            if !detail.isEmpty {
                                Text(detail)
                                    .font(AdibasaTheme.caption(13.5))
                            }
                        }
                    }
                    Spacer()
                }
                .foregroundStyle(feedback.isCorrect ? AdibasaTheme.successText : AdibasaTheme.destructiveText)

                Button(currentIndex + 1 < lesson.challenges.count ? "Lanjut" : "Lihat Hasil") {
                    advanceOrFinish()
                }
                .buttonStyle(AdibasaPrimaryButtonStyle(
                    color: feedback.isCorrect ? AdibasaTheme.brandGreenDark : AdibasaTheme.destructive
                ))
            }
            .padding(16)
            .background(feedback.isCorrect ? AdibasaTheme.successBackground : AdibasaTheme.destructiveBg)
        } else {
            switch challenge.payload {
            case .matchingCards:
                EmptyView()
            default:
                let canCheck: Bool = {
                    switch challenge.payload {
                    case .multipleChoice: return selectedOptionText != nil
                    case .ordering: return !selectedOrderTokens.isEmpty
                    case .matchingCards: return false
                    }
                }()

                Button("Periksa Jawaban") {
                    checkCurrentAnswer(challenge)
                }
                .buttonStyle(AdibasaPrimaryButtonStyle(
                    color: canCheck ? AdibasaTheme.brandGreen : AdibasaTheme.outlineTan
                ))
                .disabled(!canCheck)
                .padding(16)
            }
        }
    }

    private func checkCurrentAnswer(_ challenge: Challenge) {
        switch challenge.payload {
        case .multipleChoice(let options):
            guard let chosen = options.first(where: { $0.text == selectedOptionText }) else { return }
            if chosen.correct {
                correctCount += 1
                appState.soundManager.playCorrect()
                feedbackState = .correct(detail: "Wangsulanmu tepat!")
            } else {
                appState.soundManager.playWrong()
                let right = options.first(where: { $0.correct })?.text ?? ""
                feedbackState = .wrong(detail: "Jawaban sing bener: \(right)")
            }

        case .ordering(_, let correctAnswers):
            let userSentence = selectedOrderTokens.map(\.text).joined(separator: " ")
            let expected = correctAnswers.joined(separator: " ")
            if userSentence.caseInsensitiveCompare(expected) == .orderedSame {
                correctCount += 1
                appState.soundManager.playCorrect()
                feedbackState = .correct(detail: expected)
            } else {
                appState.soundManager.playWrong()
                feedbackState = .wrong(detail: "Urutan sing bener: \(expected)")
            }

        case .matchingCards:
            break
        }
    }

    private func advanceOrFinish() {
        if currentIndex + 1 < lesson.challenges.count {
            currentIndex += 1
            prepareChallengeState()
        } else {
            let learned = lesson.challenges.compactMap(\.wordToLearn)
            let outcome = appState.completeLesson(
                lessonId: lesson.id,
                correctCount: correctCount,
                totalCount: lesson.challenges.count,
                learnedWords: learned
            )
            completionOutcome = outcome
        }
    }

    private func prepareChallengeState() {
        feedbackState = nil
        selectedOptionText = nil
        selectedOrderTokens = []
        availableOrderTokens = []
        matchedPairIDs = []
        selectedJawaCard = nil
        selectedIndoCard = nil
        shuffledIndoCards = []
        matchingMistakes = 0

        guard let challenge = currentChallenge else { return }
        switch challenge.payload {
        case .ordering(let wordBank, _):
            availableOrderTokens = wordBank.shuffled().enumerated().map {
                IndexedToken(id: $0.offset, text: $0.element)
            }
        case .matchingCards(let cards):
            shuffledIndoCards = cards.shuffled()
        case .multipleChoice:
            break
        }
    }
}

private struct WrappingTokenChips: View {
    let tokens: [ChallengeRunnerView.IndexedToken]
    let isSelectedStyle: Bool
    let onTap: (ChallengeRunnerView.IndexedToken) -> Void

    private let columns = [GridItem(.adaptive(minimum: 84), spacing: 8)]

    var body: some View {
        LazyVGrid(columns: columns, alignment: .leading, spacing: 8) {
            ForEach(tokens) { token in
                Button {
                    onTap(token)
                } label: {
                    Text(token.text)
                        .font(AdibasaTheme.bodyMedium(15))
                        .foregroundStyle(isSelectedStyle ? .white : AdibasaTheme.brandBrown)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .frame(maxWidth: .infinity)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(isSelectedStyle ? AdibasaTheme.brandGreen : AdibasaTheme.surfaceCard)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(AdibasaTheme.outlineTan.opacity(0.5), lineWidth: isSelectedStyle ? 0 : 1)
                        )
                }
                .buttonStyle(.plain)
            }
        }
    }
}
