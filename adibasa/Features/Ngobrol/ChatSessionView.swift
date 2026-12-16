import SwiftUI

struct ChatSessionView: View {
    @Environment(AppState.self) private var appState

    let persona: ArekanPersona

    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var drafts: [String: String] = [:]
    @State private var proposedDraft: String?
    @State private var followReplies = true

    private var draftText: String {
        get { drafts[persona.id, default: ""] }
        nonmutating set { drafts[persona.id] = newValue }
    }

    private var ready: Bool { appState.modelManager.state.isReady }

    @State private var isGenerating = false
    @State private var isWarmingModel = false
    @State private var characterEmotion: RiveEmotion = .neutral
    @State private var emotionRelaxTask: Task<Void, Never>?
    @State private var generationTask: Task<Void, Never>?
    @State private var errorBanner: String?
    @State private var lookupRequest: WordLookupItem?
    @State private var practiceAfterLookup: CafeLesson.Reply?
    @State private var guidedAfterLookup: GuidedPracticeRequest?
    @FocusState private var isComposerFocused: Bool

    private var messages: [ChatMessage] {
        appState.chatStore.messages(for: persona.id)
    }

    private var isStreamingReply: Bool {
        isGenerating && !isWarmingModel
    }

    private var isUserTyping: Bool {
        !isGenerating && !draftText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var liveCharacterState: RiveCharacterState {
        RiveCharacterState(
            isListening: isUserTyping,
            isThinking: isWarmingModel,
            isTalking: isStreamingReply,
            emotion: characterEmotion
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            if let errorBanner {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                    Text(errorBanner)
                        .font(.caption)
                    Spacer()
                    Button {
                        self.errorBanner = nil
                    } label: {
                        Image(systemName: "xmark")
                            .font(.caption.weight(.bold))
                            .frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Tutup peringatan")
                }
                .foregroundStyle(AdibasaTheme.destructiveText)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(AdibasaTheme.destructiveBg)
            }

            // Keep the live face outside the scrolling transcript, including the first draft.
            if ready, isComposerFocused || (!messages.isEmpty && !typeSize.isAccessibilitySize),
               let asset = RiveCharacterAsset.from(persona: persona) {
                let isActive = isStreamingReply || isWarmingModel || isUserTyping
                let compactHeight: CGFloat = typeSize.isAccessibilitySize ? 80 : 112
                ZStack {
                    PersonaStageBackdrop(personaId: persona.id, showAtmosphere: true, isLandscape: true)
                    RiveCharacterView(
                        character: asset,
                        state: liveCharacterState,
                        framing: .videoCall
                    )
                }
                .frame(maxWidth: .infinity)
                .frame(height: isComposerFocused ? compactHeight : 188)
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .strokeBorder(
                            isActive ? AdibasaTheme.brandGreen : AdibasaTheme.outlineTan.opacity(0.38),
                            lineWidth: isActive ? 2 : 1
                        )
                )
                .shadow(
                    color: (isActive ? AdibasaTheme.brandGreen : .black).opacity(isActive ? 0.20 : 0.14),
                    radius: isActive ? 14 : 8,
                    y: 4
                )
                .contentShape(Rectangle())
                .onTapGesture { isComposerFocused = false }
                .padding(.horizontal, 16)
                .padding(.top, 6)
                .padding(.bottom, 10)
                .animation(.easeInOut(duration: 0.2), value: isActive)
                .accessibilityHidden(true)
            }

            // Transcript or Empty Persona Welcome
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 14) {
                        if messages.isEmpty && !isComposerFocused && (ready || draftText.isEmpty) {
                            welcome
                        }
                        if !ready {
                            if !draftText.isEmpty {
                                AdibasaCard {
                                    VStack(alignment: .leading, spacing: 8) {
                                        Text("Draf latihan")
                                            .font(AdibasaTheme.heading)
                                            .accessibilityAddTraits(.isHeader)
                                        Text(draftText)
                                        Text("Setelah unduhan selesai, kamu bisa mengedit dan mengirim pesan ini.")
                                            .font(.subheadline)
                                            .foregroundStyle(AdibasaTheme.secondaryInk)
                                        Button(role: .destructive) {
                                            draftText = ""
                                        } label: {
                                            Text("Hapus draf")
                                                .foregroundStyle(AdibasaTheme.destructiveText)
                                                .frame(minHeight: 44)
                                                .contentShape(Rectangle())
                                        }
                                    }
                                    .foregroundStyle(AdibasaTheme.brandBrown)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                }
                            }
                            ModelSetupCard()
                            Button("Latihan percakapan tanpa unduh") {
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
                            .buttonStyle(AdibasaPrimaryButtonStyle())
                            .accessibilityIdentifier("ngobrol.offlineGuidedPractice")
                            Button("Belajar dulu tanpa mengunduh") { appState.selectedTab = .belajar }
                                .font(.headline)
                                .frame(minHeight: 44)
                        } else if messages.isEmpty {
                            starters
                        }
                        if !messages.isEmpty {
                            if messages.contains(where: { $0.role == .assistant && !$0.text.isEmpty }) {
                                Text("Ketuk kata bergaris untuk melihat artinya.")
                                    .font(.subheadline)
                                    .foregroundStyle(AdibasaTheme.secondaryInk)
                            }
                            ForEach(messages) { message in
                                ChatBubbleView(
                                    message: message,
                                    persona: persona,
                                    isStreaming: isGenerating && message.id == messages.last?.id && message.role == .assistant,
                                    isWarmingModel: isWarmingModel && message.id == messages.last?.id && message.text.isEmpty,
                                    dictionaryStore: appState.dictionaryStore,
                                    onTapWord: { tapped in
                                        Haptics.light()
                                        lookupRequest = WordLookupItem(word: tapped, sentence: message.text)
                                    }
                                )
                                .id(message.id)
                            }
                        }

                        Color.clear
                            .frame(height: 8)
                            .id("bottom-anchor")
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 12)
                }
                .defaultScrollAnchor(messages.isEmpty ? nil : .bottom, for: .initialOffset)
                .defaultScrollAnchor(followReplies && !messages.isEmpty ? .bottom : nil, for: .sizeChanges)
                .scrollDismissesKeyboard(.interactively)
                .onScrollPhaseChange { _, phase, context in
                    if phase == .interacting || phase == .idle {
                        let geometry = context.geometry
                        followReplies = geometry.visibleRect.maxY >= geometry.contentSize.height - 60
                    }
                }
                .overlay(alignment: .bottomTrailing) {
                    if !followReplies && !messages.isEmpty {
                        Button("Ke pesan terbaru", systemImage: "arrow.down") {
                            followReplies = true
                            proxy.scrollTo("bottom-anchor", anchor: .bottom)
                        }
                        .buttonStyle(.glass)
                        .padding()
                    }
                }
                .onChange(of: messages.count) { _, _ in
                    guard ready else { return }
                    withAnimation(.easeOut(duration: 0.2)) {
                        proxy.scrollTo("bottom-anchor", anchor: .bottom)
                    }
                }
                .onChange(of: messages.last?.text) { _, _ in
                    guard followReplies, ready else { return }
                    proxy.scrollTo("bottom-anchor", anchor: .bottom)
                }
            }

            if ready {
                HStack(alignment: .bottom, spacing: 8) {
                    if isComposerFocused {
                        Button {
                            isComposerFocused = false
                        } label: {
                            Image(systemName: "keyboard.chevron.compact.down")
                                .font(.title3)
                                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                                .foregroundStyle(AdibasaTheme.brandBrown)
                                .frame(width: 44, height: 44)
                                .contentShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .glassEffect(.regular.interactive(), in: .circle)
                        .padding(.bottom, 5)
                        .accessibilityLabel("Sembunyikan papan ketik")
                    }
                    composerBar
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
            }
        }
        .alert("Ganti draf pesan?", isPresented: Binding(
            get: { proposedDraft != nil },
            set: { if !$0 { proposedDraft = nil } }
        ), presenting: proposedDraft) { suggestion in
            Button("Batal", role: .cancel) {}
            Button("Tambahkan ke draf") {
                draftText += "\n" + suggestion
                isComposerFocused = ready
            }
            Button("Ganti draf", role: .destructive) {
                draftText = suggestion
                isComposerFocused = ready
            }
        } message: { _ in
            Text("Kamu sudah punya pesan yang belum dikirim.")
        }
        .onAppear {
            consumePendingDraftIfNeeded()
        }
        .onChange(of: appState.pendingChatDraft) { _, _ in
            consumePendingDraftIfNeeded()
        }
        .onChange(of: persona.id) { _, _ in
            isComposerFocused = false
            errorBanner = nil
            followReplies = true
            stopGeneration()
            emotionRelaxTask?.cancel()
            characterEmotion = .neutral
        }
        .sheet(item: $lookupRequest, onDismiss: {
            if let practiceAfterLookup {
                appState.cafePractice = practiceAfterLookup
                self.practiceAfterLookup = nil
            } else if let guidedAfterLookup {
                appState.guidedPractice = guidedAfterLookup
                self.guidedAfterLookup = nil
            }
        }) { item in
            WordLookupSheet(word: item.word, sentence: item.sentence) { entry in
                lookupRequest = nil
                if let goal = CafeLesson.practice(for: entry.id) {
                    practiceAfterLookup = goal
                    return
                }
                if let sense = appState.dictionaryStore.resolvedSense(for: entry), sense.practiceCard != nil {
                    guidedAfterLookup = GuidedPracticeRequest(senseId: sense.id, source: .guidedNgobrol)
                    return
                }
                suggest("Rek, tulung gawekna conto ukara liyane nganggo tembung \"\(entry.word)\" (\(entry.definition)) dong!")
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
    }

    // MARK: - Persona Welcome & Starter Prompts

    private var welcome: some View {
        VStack(spacing: 8) {
            if let asset = RiveCharacterAsset.from(persona: persona) {
                ZStack {
                    PersonaStageBackdrop(personaId: persona.id, showAtmosphere: true, isLandscape: true)
                    RiveCharacterView(character: asset, state: .happy, framing: .videoCall)
                }
                .frame(height: typeSize.isAccessibilitySize ? 132 : 210)
                .clipShape(.rect(cornerRadius: AdibasaTheme.cardRadius))
                .accessibilityElement(children: .ignore)
                .accessibilityHidden(true)
            }
            Text("Piye kabare, Rek?")
                .font(AdibasaTheme.displayTitle)
                .foregroundStyle(AdibasaTheme.brandBrown)
                .padding(.top, 6)
            Text("Apa kabar, teman?")
                .font(.body)
                .foregroundStyle(AdibasaTheme.secondaryInk)
        }
        .multilineTextAlignment(.center)
        .padding(.vertical, 10)
    }

    private var starters: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Pilih pesan untuk diedit")
                .font(.subheadline)
                .foregroundStyle(AdibasaTheme.secondaryInk)
                .padding(.horizontal, 4)

            ForEach(appState.personaStore.starterPrompts(for: persona), id: \.self) { prompt in
                Button {
                    Haptics.light()
                    suggest(prompt)
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "sparkles")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(AdibasaTheme.brandGreen)
                        Text(prompt)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(AdibasaTheme.brandBrown)
                            .multilineTextAlignment(.leading)
                        Spacer()
                        Image(systemName: "pencil")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(AdibasaTheme.secondaryInk)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(AdibasaTheme.surfaceCard)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(AdibasaTheme.outlineTan.opacity(0.38), lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
                .disabled(isGenerating)
            }
        }
    }

    // MARK: - Composer Bar

    private var composerBar: some View {
        HStack(alignment: .bottom, spacing: 10) {
            TextField("Tulis pesan…", text: Binding(get: { draftText }, set: { draftText = $0 }), axis: .vertical)
                .font(.body)
                .foregroundStyle(AdibasaTheme.brandBrown)
                .lineLimit(1...(typeSize.isAccessibilitySize ? 2 : 4))
                .focused($isComposerFocused)
                .padding(.vertical, 10)
                .padding(.leading, 14)
                // Center a single line against the 44 pt action and its 5 pt insets.
                .frame(minHeight: 54)
                .submitLabel(.send)
                .onSubmit {
                    if !isGenerating {
                        sendMessage(draftText)
                    }
                }

            if isGenerating {
                Button {
                    Haptics.medium()
                    stopGeneration()
                } label: {
                    Image(systemName: "stop.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(AdibasaTheme.destructiveText)
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(AdibasaTheme.destructiveBg))
                }
                .padding(5)
                .accessibilityLabel("Hentikan balasan")
            } else {
                let canSend = !draftText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                Button {
                    Haptics.light()
                    sendMessage(draftText)
                } label: {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(canSend ? AdibasaTheme.onAction : AdibasaTheme.secondaryInk)
                        .frame(width: 44, height: 44)
                        .background(
                            Circle().fill(canSend ? AdibasaTheme.brandGreen : AdibasaTheme.surfaceCard)
                        )
                }
                .disabled(!canSend)
                .padding(5)
                .accessibilityLabel("Kirim pesan")
            }
        }
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 24))
    }

    // MARK: - Actions

    private func suggest(_ suggestion: String) {
        if !draftText.isEmpty && draftText != suggestion {
            proposedDraft = suggestion
        } else {
            draftText = suggestion
            isComposerFocused = ready
        }
    }

    private func consumePendingDraftIfNeeded() {
        if let pending = appState.pendingChatDraft, !pending.isEmpty {
            suggest(pending)
            appState.pendingChatDraft = nil
        }
    }

    private func sendMessage(_ rawText: String) {
        let trimmed = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isGenerating else { return }

        guard let modelURL = appState.modelManager.installedModelURL else { return }
        followReplies = true
        errorBanner = nil
        draftText = ""

        let activePersona = persona
        let personaId = activePersona.id
        appState.chatStore.appendMessage(ChatMessage(role: .user, text: trimmed), personaId: personaId)
        let historySnapshot = appState.chatStore.messages(for: personaId)
        let placeholder = appState.chatStore.appendMessage(
            ChatMessage(role: .assistant, text: ""),
            personaId: personaId
        )

        let facts = appState.chatStore.userFacts
        let settings = appState.chatStore.generationSettings
        let learnerContext = appState.learningCourse.learnerChatContext(for: appState.currentUser.progress)

        isGenerating = true
        isWarmingModel = true
        emotionRelaxTask?.cancel()
        characterEmotion = .neutral

        generationTask = Task {
            var accumulated = ""
            do {
                let stream = await appState.lmEngine.streamReply(
                    modelURL: modelURL,
                    persona: activePersona,
                    userFacts: facts,
                    conversationHistory: historySnapshot,
                    settings: settings,
                    learnerContext: learnerContext
                )
                for try await piece in stream {
                    if isWarmingModel {
                        isWarmingModel = false
                    }
                    accumulated += piece
                    let cleaned = sanitizeModelOutput(accumulated)
                    let detected = ArekanEmotionDetector.detect(from: cleaned)
                    if detected != .neutral {
                        characterEmotion = detected
                    }
                    appState.chatStore.updateMessageText(
                        id: placeholder.id,
                        text: cleaned,
                        personaId: personaId,
                        persist: false
                    )
                }

                let finalReply = sanitizeModelOutput(accumulated).trimmingCharacters(in: .whitespacesAndNewlines)
                if finalReply.isEmpty {
                    appState.chatStore.removeMessage(id: placeholder.id, personaId: personaId)
                } else {
                    characterEmotion = ArekanEmotionDetector.detect(from: finalReply)
                    scheduleEmotionRelaxation()
                    appState.chatStore.updateMessageText(
                        id: placeholder.id,
                        text: finalReply,
                        personaId: personaId,
                        persist: true
                    )
                }
            } catch {
                if !Task.isCancelled {
                    if accumulated.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        appState.chatStore.removeMessage(id: placeholder.id, personaId: personaId)
                    } else {
                        appState.chatStore.saveNow()
                    }
                    errorBanner = "Balasan terhenti. Coba kirim pesan lagi."
                }
            }
            isWarmingModel = false
            isGenerating = false
            generationTask = nil
        }
    }

    private func stopGeneration() {
        generationTask?.cancel()
        generationTask = nil
        Task { await appState.lmEngine.cancelCurrentGeneration() }
        appState.chatStore.saveNow()
        isWarmingModel = false
        isGenerating = false
    }

    private func scheduleEmotionRelaxation() {
        emotionRelaxTask?.cancel()
        emotionRelaxTask = Task {
            try? await Task.sleep(for: .seconds(4.5))
            guard !Task.isCancelled, !isGenerating else { return }
            characterEmotion = .neutral
        }
    }

    /// Strips any stray Gemma 4 channel tags if ever emitted.
    private func sanitizeModelOutput(_ raw: String) -> String {
        var text = raw
        if let start = text.range(of: "<|channel>thought"),
           let end = text.range(of: "<channel|>") {
            text.removeSubrange(start.lowerBound..<end.upperBound)
        }
        return text.trimmingCharacters(in: .newlines)
    }
}

// MARK: - Chat Bubble with Native Tap-Word Kamus Lookup

private struct ChatBubbleView: View {
    let message: ChatMessage
    let persona: ArekanPersona
    let isStreaming: Bool
    let isWarmingModel: Bool
    let dictionaryStore: DictionaryStore
    let onTapWord: (String) -> Void

    private var isUser: Bool { message.role == .user }

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            if isUser {
                Spacer(minLength: 48)
            } else {
                PersonaAvatarBadge(name: persona.name, accentHex: persona.accentHex, size: 30)
            }

            VStack(alignment: isUser ? .trailing : .leading, spacing: 4) {
                if isWarmingModel {
                    HStack(spacing: 8) {
                        ProgressView()
                            .controlSize(.small)
                        Text("Lagi mikir...")
                            .font(.subheadline)
                            .foregroundStyle(AdibasaTheme.secondaryInk)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 11)
                    .background(bubbleBackground)
                } else {
                    Text(tappableAttributedText)
                        .font(.body)
                        .tint(isUser ? AdibasaTheme.onAction : AdibasaTheme.brandBrown)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .background(bubbleBackground)
                        .environment(\.openURL, OpenURLAction { url in
                            guard url.scheme == "adibasa-word",
                                  let encoded = url.host,
                                  let decoded = encoded.removingPercentEncoding else {
                                return .discarded
                            }
                            onTapWord(decoded)
                            return .handled
                        })
                }
            }

            if !isUser {
                Spacer(minLength: 36)
            }
        }
    }

    @ViewBuilder
    private var bubbleBackground: some View {
        if isUser {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(AdibasaTheme.brandGreen)
        } else {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(AdibasaTheme.surfaceCard)
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(AdibasaTheme.outlineTan.opacity(0.32), lineWidth: 1)
                )
        }
    }

    private var tappableAttributedText: AttributedString {
        var result = AttributedString()
        let tokens = JavaneseWordTokenizer.tokenize(message.text)

        for token in tokens {
            var segment = AttributedString(token.raw)
            segment.foregroundColor = isUser ? AdibasaTheme.onAction : AdibasaTheme.brandBrown

            if !isUser, let clean = token.normalizedWord,
               let encoded = clean.addingPercentEncoding(withAllowedCharacters: .urlHostAllowed),
               let url = URL(string: "adibasa-word://\(encoded)") {
                segment.link = url
                if dictionaryStore.containsWord(clean) {
                    segment.underlineStyle = Text.LineStyle(pattern: .dot, color: AdibasaTheme.brandGreenDark)
                }
            }
            result.append(segment)
        }

        if isStreaming {
            var cursor = AttributedString(" ▍")
            cursor.foregroundColor = AdibasaTheme.brandGreen
            result.append(cursor)
        }
        return result
    }
}

private struct WordLookupItem: Identifiable {
    let word: String
    let sentence: String?
    var id: String { "\(word)|\(sentence ?? "")" }
}
