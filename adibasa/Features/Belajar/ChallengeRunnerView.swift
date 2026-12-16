import SwiftUI

struct ChallengeRunnerView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    let lesson: Lesson
    var practiceOnly = false

    @State private var reply = ""
    @State private var showExample = false
    @State private var unknownReply = false
    @FocusState private var writing: Bool

    @State private var currentIndex = 0
    @State private var correctCount = 0
    @State private var confirmExit = false
    @State private var mismatch: String?
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.verticalSizeClass) private var verticalSizeClass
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

        static func completedMatching(retries: Int) -> Self {
            let detail = retries == 0
                ? "Semua pasangan cocok."
                : "Semua pasangan cocok setelah \(retries) kali mencoba lagi."
            return .correct(detail: detail)
        }

        var title: String { isCorrect ? "Bener, Rek!" : "Belum tepat" }

        var detail: String {
            switch self {
            case .correct(let detail), .wrong(let detail): detail
            }
        }

        var summary: String { "\(title) \(detail)" }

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

    private var editingReply: Bool {
        guard let challenge = currentChallenge, case .reply = challenge.payload else { return false }
        return writing
    }

    private var progressFraction: Double {
        guard !lesson.challenges.isEmpty else { return 0 }
        return Double(currentIndex + (feedbackState == nil ? 0 : 1)) / Double(lesson.challenges.count)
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
                            if currentIndex > 0 || feedbackState != nil || selectedOptionText != nil ||
                                !reply.isEmpty || !selectedOrderTokens.isEmpty || !matchedPairIDs.isEmpty || matchingMistakes > 0 {
                                confirmExit = true
                            } else {
                                dismiss()
                            }
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 17, weight: .bold))
                                .foregroundStyle(AdibasaTheme.brandBrown)
                                .frame(width: 44, height: 44)
                        }
                        .buttonStyle(.glass)
                        .buttonBorderShape(.circle)
                        .accessibilityLabel("Keluar dari pelajaran")

                        ProgressView(value: progressFraction)
                            .tint(AdibasaTheme.brandGreen)
                            .accessibilityLabel("Progres pelajaran")

                        Text("\(currentIndex + 1)/\(lesson.challenges.count)")
                            .font(.caption.monospacedDigit().weight(.bold))
                            .accessibilityLabel("Soal \(currentIndex + 1) dari \(lesson.challenges.count)")
                            .foregroundStyle(AdibasaTheme.secondaryInk)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, editingReply ? 8 : 12)

                    ScrollViewReader { proxy in
                        ScrollView {
                            VStack(alignment: .leading, spacing: editingReply ? 12 : 20) {
                                VStack(alignment: .leading, spacing: editingReply ? 8 : 6) {
                                    if !challenge.instruction.isEmpty && !editingReply {
                                        Text(challenge.instruction)
                                            .font(.subheadline)
                                            .foregroundStyle(AdibasaTheme.brandGreenDark)
                                    }
                                    if let scene = challenge.scene {
                                        CafeSceneView(scene: scene, compact: editingReply)
                                            .id(challenge.id)
                                            .padding(.vertical, editingReply ? 0 : 4)
                                    }
                                    Text(challenge.question)
                                        .font(editingReply ? .headline : AdibasaTheme.heading)
                                        .foregroundStyle(AdibasaTheme.brandBrown)
                                        .fixedSize(horizontal: false, vertical: true)
                                        .accessibilityAddTraits(.isHeader)
                                }
                                .id("question")

                                switch challenge.payload {
                                case .reply(let goal):
                                    replyBody(challenge, goal: goal)
                                case .multipleChoice(let options):
                                    multipleChoiceBody(options: options)
                                case .ordering(_, let correctAnswers):
                                    orderingBody(correctAnswers: correctAnswers)
                                case .matchingCards(let cards):
                                    matchingCardsBody(cards: cards)
                                }

                                if let feedback = feedbackState {
                                    resultPanel(feedback).id("feedback")
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, editingReply ? 10 : 16)
                        }
                        .scrollDismissesKeyboard(.interactively)
                        .onChange(of: writing) { _, focused in
                            if focused && editingReply && !typeSize.isAccessibilitySize && verticalSizeClass != .compact {
                                proxy.scrollTo("question", anchor: .top)
                            }
                        }
                        .onChange(of: feedbackState) { _, feedback in
                            if let feedback {
                                proxy.scrollTo("feedback", anchor: .bottom)
                                AccessibilityNotification.Announcement(feedback.summary).post()
                            }
                        }
                        .onChange(of: currentIndex) { _, _ in
                            proxy.scrollTo("question", anchor: .top)
                            AccessibilityNotification.Announcement(challenge.question).post()
                        }
                        .safeAreaInset(edge: .bottom) {
                            bottomBar(for: challenge)
                        }
                    }
                }
            }
        }
        .onAppear { prepareChallengeState() }
        .alert("Keluar dari pelajaran?", isPresented: $confirmExit) {
            Button("Lanjut belajar", role: .cancel) {}
            Button("Keluar tanpa menyimpan", role: .destructive) { dismiss() }
        } message: {
            Text("Jawaban dalam sesi ini akan hilang. Hasil pelajaran sebelumnya tetap tersimpan.")
        }
    }

    private func replyBody(_ challenge: Challenge, goal: CafeLesson.Reply) -> some View {
        VStack(alignment: .leading, spacing: editingReply ? 6 : 8) {
            HStack(spacing: 8) {
                TextField("Balas Bima…", text: $reply)
                    .focused($writing)
                    .autocorrectionDisabled()
                    .submitLabel(.send)
                    .onSubmit { checkCurrentAnswer(challenge) }
                    .onChange(of: reply) { unknownReply = false }
                    .disabled(feedbackState != nil)
                    .padding(.horizontal, 14)
                    .padding(.vertical, editingReply ? 12 : 14)
                    .background(AdibasaTheme.surfaceCard, in: .rect(cornerRadius: 16))
                    .overlay {
                        RoundedRectangle(cornerRadius: 16)
                            .strokeBorder(writing ? AdibasaTheme.brandGreen : AdibasaTheme.outlineTan)
                    }
                    .accessibilityIdentifier("cafe.reply")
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
                Text("Jawaban ini belum bisa dinilai. Coba jawab dengan satu kata.")
                    .foregroundStyle(AdibasaTheme.secondaryInk)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if showExample {
                Text("Contoh jawaban · \(goal.example)")
                    .font(.headline)
                    .fixedSize(horizontal: false, vertical: true)
            } else if feedbackState == nil {
                Button("Lihat contoh jawaban") {
                    writing = false
                    showExample = true
                }
                .frame(minHeight: 44)
            }
        }
        .foregroundStyle(AdibasaTheme.brandBrown)
        .id("reply")
    }

    // MARK: - Multiple Choice

    private func multipleChoiceBody(options: [ChallengeOption]) -> some View {
        VStack(spacing: 12) {
            ForEach(options) { option in
                let isSelected = selectedOptionText == option.text
                let right = feedbackState != nil && option.correct
                let wrong = feedbackState != nil && isSelected && !option.correct
                let accent = wrong ? AdibasaTheme.destructiveText : AdibasaTheme.brandGreenDark
                let symbol = right ? "checkmark.circle.fill" : wrong ? "xmark.circle.fill" :
                    isSelected ? "circle.inset.filled" : "circle"

                Button {
                    guard feedbackState == nil else { return }
                    Haptics.light()
                    selectedOptionText = option.text
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            if right || wrong {
                                Text(right ? "Jawaban benar" : "Jawabanmu")
                                    .font(.subheadline.bold())
                                    .foregroundStyle(accent)
                            }
                            Text(option.text)
                                .font(.body.weight(.medium))
                                .foregroundStyle(AdibasaTheme.brandBrown)
                                .multilineTextAlignment(.leading)
                        }
                        Spacer(minLength: 4)
                        Image(systemName: symbol)
                            .font(.title3)
                            .foregroundStyle(right || isSelected ? accent : AdibasaTheme.secondaryInk)
                            .accessibilityHidden(true)
                    }
                    .padding(16)
                    .background(wrong ? AdibasaTheme.destructiveBg : right ? AdibasaTheme.successBackground :
                        isSelected ? AdibasaTheme.brandGreen.opacity(0.12) : AdibasaTheme.surfaceCard,
                        in: .rect(cornerRadius: 16))
                    .overlay {
                        RoundedRectangle(cornerRadius: 16)
                            .strokeBorder(right || isSelected ? accent : AdibasaTheme.outlineTan.opacity(0.5),
                                          lineWidth: right || isSelected ? 2 : 1)
                    }
                }
                .accessibilityAddTraits(isSelected ? .isSelected : [])
                .disabled(feedbackState != nil)
                .buttonStyle(LessonAnswerStyle())
            }
        }
    }

    // MARK: - Ordering

    private func orderingBody(correctAnswers: [String]) -> some View {
        VStack(alignment: .leading, spacing: 20) {
            // Answer tray
            AdibasaCard(padding: 14) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Jawabanmu · \(selectedOrderTokens.count) dari \(correctAnswers.count) kata")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AdibasaTheme.secondaryInk)

                    if selectedOrderTokens.isEmpty {
                        Text("Ketuk kata di bawah untuk menyusun kalimat.")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(AdibasaTheme.secondaryInk)
                            .padding(.vertical, 12)
                    } else {
                        if feedbackState == nil {
                            Text("Ketuk lagi untuk menghapus kata.")
                                .font(.caption)
                                .foregroundStyle(AdibasaTheme.secondaryInk)
                        }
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
                Text("Pilihan kata")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AdibasaTheme.secondaryInk)

                WrappingTokenChips(tokens: availableOrderTokens, isSelectedStyle: false) { token in
                    guard feedbackState == nil else { return }
                    Haptics.light()
                    availableOrderTokens.removeAll { $0.id == token.id }
                    selectedOrderTokens.append(token)
                }
                .disabled(selectedOrderTokens.count >= correctAnswers.count)
            }
        }
        .disabled(feedbackState != nil)
    }

    // MARK: - Matching Cards

    private func matchingCardsBody(cards: [MatchingCard]) -> some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 16)) : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
        return layout {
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
            HStack(spacing: 6) {
                if isMatched || isSelected {
                    Image(systemName: isMatched ? "checkmark" : "circle.inset.filled")
                        .accessibilityHidden(true)
                }
                Text(text)
            }
            .font(.body.weight(.medium))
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
        .buttonStyle(LessonAnswerStyle())
        .accessibilityValue(isMatched ? "Sudah cocok" : isSelected ? "Dipilih" : "")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .disabled(isMatched)
    }

    private func evaluateMatchingSelection(totalCards: Int) {
        guard let jawa = selectedJawaCard, let indo = selectedIndoCard else { return }
        if jawa.id == indo.id {
            mismatch = nil
            matchedPairIDs.insert(jawa.id)
            selectedJawaCard = nil
            selectedIndoCard = nil
            appState.soundManager.playCorrect()

            if matchedPairIDs.count == totalCards {
                feedbackState = .completedMatching(retries: matchingMistakes)
            }
        } else {
            matchingMistakes += 1
            let message = "“\(jawa.jawa)” dan “\(indo.indonesia)” belum cocok. Coba lagi."
            mismatch = message
            AccessibilityNotification.Announcement(message).post()
            appState.soundManager.playWrong()
            selectedJawaCard = nil
            selectedIndoCard = nil
        }
    }

    // MARK: - Bottom Bar

    private func resultPanel(_ feedback: FeedbackState) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(feedback.title, systemImage: feedback.isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill")
                .font(.headline)
            Text(feedback.detail).font(.body)
        }
        .foregroundStyle(feedback.isCorrect ? AdibasaTheme.successText : AdibasaTheme.destructiveText)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(feedback.isCorrect ? AdibasaTheme.successBackground : AdibasaTheme.destructiveBg,
                    in: .rect(cornerRadius: 16))
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func bottomBar(for challenge: Challenge) -> some View {
        if feedbackState != nil {
            Button(currentIndex + 1 < lesson.challenges.count ? "Lanjut" : practiceOnly ? "Selesai" : "Lihat hasil") {
                advanceOrFinish()
            }
            .buttonStyle(AdibasaPrimaryButtonStyle(floating: true))
            .padding(16)
        } else if case .matchingCards = challenge.payload {
            if let mismatch {
                Label(typeSize.isAccessibilitySize ? "Belum cocok. Coba lagi." : mismatch, systemImage: "arrow.clockwise")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(AdibasaTheme.destructiveText)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(AdibasaTheme.destructiveBg)
            }
        } else {
            let canCheck = switch challenge.payload {
            case .reply: !reply.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            case .multipleChoice: selectedOptionText != nil
            case .ordering(_, let expected): !expected.isEmpty && selectedOrderTokens.count == expected.count
            case .matchingCards: false
            }

            Button("Periksa jawaban") { checkCurrentAnswer(challenge) }
                .buttonStyle(AdibasaPrimaryButtonStyle(floating: true))
                .disabled(!canCheck)
                .padding(.horizontal, 16)
                .padding(.vertical, editingReply ? 10 : 16)
        }
    }

    private func checkCurrentAnswer(_ challenge: Challenge) {
        guard feedbackState == nil else { return }
        switch challenge.payload {
        case .reply(let goal):
            writing = false
            guard let answer = CafeLesson.Reply.recognize(reply) else {
                unknownReply = true
                AccessibilityNotification.Announcement("Coba jawab dengan satu kata.").post()
                return
            }
            if goal == answer {
                appState.soundManager.playCorrect()
                let result = showExample ? "Berhasil dengan bantuan." : "Jawabanmu tepat."
                feedbackState = .correct(detail: result + " “\(goal.example)” berarti “\(goal.meaning)”.")
            } else {
                appState.soundManager.playWrong()
                feedbackState = .wrong(detail: "Jawabanmu berarti “\(answer.meaning)”. Untuk “\(goal.meaning)”, jawab “\(goal.example)”")
            }
        case .multipleChoice(let options):
            guard let chosen = options.first(where: { $0.text == selectedOptionText }) else { return }
            if chosen.correct {
                appState.soundManager.playCorrect()
                feedbackState = .correct(detail: challenge.scene?.explanation ?? "Jawabanmu tepat.")
            } else {
                appState.soundManager.playWrong()
                let right = options.first(where: { $0.correct })?.text ?? ""
                feedbackState = .wrong(detail: challenge.scene?.explanation ?? "Jawaban yang benar: \(right)")
            }

        case .ordering(_, let correctAnswers):
            let userSentence = selectedOrderTokens.map(\.text).joined(separator: " ")
            let expected = correctAnswers.joined(separator: " ")
            if userSentence.caseInsensitiveCompare(expected) == .orderedSame {
                appState.soundManager.playCorrect()
                feedbackState = .correct(detail: expected)
            } else {
                appState.soundManager.playWrong()
                feedbackState = .wrong(detail: "Urutan yang benar: \(expected)")
            }

        case .matchingCards:
            break
        }
    }

    private func advanceOrFinish() {
        guard let feedbackState, completionOutcome == nil else { return }
        if feedbackState.isCorrect { correctCount += 1 }
        if currentIndex + 1 < lesson.challenges.count {
            currentIndex += 1
            prepareChallengeState()
        } else {
            if practiceOnly { dismiss(); return }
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
        writing = false
        reply = ""
        unknownReply = false
        showExample = false
        selectedOptionText = nil
        selectedOrderTokens = []
        availableOrderTokens = []
        matchedPairIDs = []
        selectedJawaCard = nil
        selectedIndoCard = nil
        shuffledIndoCards = []
        matchingMistakes = 0
        mismatch = nil

        guard let challenge = currentChallenge else { return }
        switch challenge.payload {
        case .ordering(let wordBank, _):
            availableOrderTokens = wordBank.shuffled().enumerated().map {
                IndexedToken(id: $0.offset, text: $0.element)
            }
        case .matchingCards(let cards):
            shuffledIndoCards = cards.shuffled()
        case .multipleChoice, .reply:
            break
        }
    }
}

/// Completed answers remain study material. Keep their labels at full contrast.
private struct LessonAnswerStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.8 : 1)
    }
}

private struct WrappingTokenChips: View {
    let tokens: [ChallengeRunnerView.IndexedToken]
    let isSelectedStyle: Bool
    let onTap: (ChallengeRunnerView.IndexedToken) -> Void

    @ScaledMetric(relativeTo: .body) private var chipWidth: CGFloat = 100

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: chipWidth), spacing: 8)], alignment: .leading, spacing: 8) {
            ForEach(tokens) { token in
                Button {
                    onTap(token)
                } label: {
                    Text(token.text)
                        .font(.body.weight(.medium))
                        .foregroundStyle(isSelectedStyle ? AdibasaTheme.onAction : AdibasaTheme.brandBrown)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(isSelectedStyle ? AdibasaTheme.brandGreen : AdibasaTheme.surfaceCard)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(AdibasaTheme.outlineTan.opacity(0.5), lineWidth: isSelectedStyle ? 0 : 1)
                        )
                }
                .buttonStyle(LessonAnswerStyle())
            }
        }
    }
}
