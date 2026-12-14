import SwiftUI

struct ChatSessionView: View {
    @Environment(AppState.self) private var appState

    let persona: ArekanPersona
    let onOpenModelManager: () -> Void

    @State private var draftText = ""
    @State private var isGenerating = false
    @State private var isWarmingModel = false
    @State private var characterEmotion: RiveEmotion = .neutral
    @State private var emotionRelaxTask: Task<Void, Never>?
    @State private var generationTask: Task<Void, Never>?
    @State private var errorBanner: String?
    @State private var lookupWord: String?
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

    private var companionStatusText: String {
        if isWarmingModel { return "Lagi mikir..." }
        if isStreamingReply { return "Lagi njawab..." }
        if isUserTyping { return "Ngrungokne..." }
        return appState.personaStore.vibeBadge(for: persona)
    }

    var body: some View {
        VStack(spacing: 0) {
            // Subtle offline AI status strip
            if !appState.modelManager.state.isReady {
                ModelSetupCard(onOpenDetails: onOpenModelManager)
                    .padding(.horizontal, 16)
                    .padding(.top, 10)
                    .padding(.bottom, 6)
            } else if !AdibasaModelSpec.meetsRecommendedRAM {
                HStack(spacing: 8) {
                    Image(systemName: "memorychip")
                        .font(.caption.weight(.semibold))
                    Text("Memori perangkat terbatas — balasan AI offline mungkin sedikit lebih lambat.")
                        .font(.caption)
                }
                .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.8))
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(AdibasaTheme.gold.opacity(0.16))
            }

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
                    }
                }
                .foregroundStyle(AdibasaTheme.destructiveText)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(AdibasaTheme.destructiveBg)
            }

            // Live animated character header while chatting
            if !messages.isEmpty, let asset = RiveCharacterAsset.from(persona: persona) {
                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(AdibasaTheme.surfaceCream)
                        RiveCharacterView(
                            character: asset,
                            state: liveCharacterState,
                            framing: .bust
                        )
                        .clipShape(Circle())
                    }
                    .frame(width: 56, height: 56)
                    .overlay(
                        Circle()
                            .strokeBorder(
                                (isStreamingReply || isWarmingModel) ? AdibasaTheme.brandGreen : AdibasaTheme.outlineTan.opacity(0.45),
                                lineWidth: (isStreamingReply || isWarmingModel) ? 2 : 1
                            )
                    )

                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text(persona.name)
                                .font(AdibasaTheme.subheading(15))
                                .foregroundStyle(AdibasaTheme.brandBrown)
                            AdibasaTagPill(
                                text: companionStatusText,
                                icon: isWarmingModel ? "ellipsis" : (isStreamingReply ? "waveform" : (isUserTyping ? "ear" : "sparkles")),
                                tint: (isStreamingReply || isWarmingModel) ? AdibasaTheme.brandGreen : AdibasaTheme.brandGreenDark
                            )
                        }
                        Text("Ketuk kata Jawa ing chat kanggo ndeleng artine ing Kamus")
                            .font(.caption2)
                            .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.62))
                            .lineLimit(1)
                    }
                    Spacer()
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(AdibasaTheme.surfaceCard)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(AdibasaTheme.outlineTan.opacity(0.32), lineWidth: 1)
                )
                .padding(.horizontal, 16)
                .padding(.top, 6)
                .padding(.bottom, 4)
            }

            // Transcript or Empty Persona Welcome
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 14) {
                        if messages.isEmpty {
                            personaHeroCard
                                .padding(.top, 8)
                        } else {
                            ForEach(messages) { message in
                                ChatBubbleView(
                                    message: message,
                                    persona: persona,
                                    isStreaming: isGenerating && message.id == messages.last?.id && message.role == .assistant,
                                    isWarmingModel: isWarmingModel && message.id == messages.last?.id && message.text.isEmpty,
                                    dictionaryStore: appState.dictionaryStore,
                                    onTapWord: { tapped in
                                        Haptics.light()
                                        lookupWord = tapped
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
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: messages.count) { _, _ in
                    withAnimation(.easeOut(duration: 0.2)) {
                        proxy.scrollTo("bottom-anchor", anchor: .bottom)
                    }
                }
                .onChange(of: messages.last?.text) { _, _ in
                    proxy.scrollTo("bottom-anchor", anchor: .bottom)
                }
            }

            // Floating Liquid Glass Composer
            composerBar
                .padding(.horizontal, 14)
                .padding(.top, 6)
                .padding(.bottom, 10)
        }
        .onAppear {
            consumePendingDraftIfNeeded()
        }
        .onChange(of: appState.pendingChatDraft) { _, _ in
            consumePendingDraftIfNeeded()
        }
        .onChange(of: persona.id) { _, _ in
            stopGeneration()
            emotionRelaxTask?.cancel()
            characterEmotion = .neutral
        }
        .sheet(item: Binding(
            get: { lookupWord.map { WordLookupItem(word: $0) } },
            set: { lookupWord = $0?.word }
        )) { item in
            WordLookupSheet(word: item.word) { entry in
                lookupWord = nil
                draftText = "Rek, tulung gawekna conto ukara liyane nganggo tembung \"\(entry.word)\" dong!"
                isComposerFocused = true
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
    }

    // MARK: - Persona Welcome & Starter Prompts

    private var personaHeroCard: some View {
        VStack(spacing: 16) {
            // Compact 4-character quick switcher
            HStack(spacing: 8) {
                ForEach(appState.personaStore.allOptions) { option in
                    let isSelected = option.id == persona.id
                    Button {
                        Haptics.light()
                        appState.personaStore.selectPersona(option)
                    } label: {
                        VStack(spacing: 5) {
                            RivePersonaAvatar(
                                persona: option,
                                state: isSelected ? .happy : .idle,
                                size: 44
                            )
                            .overlay(
                                Circle()
                                    .strokeBorder(isSelected ? AdibasaTheme.brandGreen : .clear, lineWidth: 2.5)
                                    .padding(-3)
                            )
                            Text(option.name)
                                .font(.system(size: 11.5, weight: isSelected ? .bold : .medium, design: .rounded))
                                .foregroundStyle(isSelected ? AdibasaTheme.brandBrown : AdibasaTheme.brandBrown.opacity(0.65))
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(isSelected ? AdibasaTheme.surfaceCard : .clear)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            AdibasaCard(padding: 18) {
                VStack(spacing: 12) {
                    if let asset = RiveCharacterAsset.from(persona: persona) {
                        RiveCharacterView(
                            character: asset,
                            state: RiveCharacterState(
                                isListening: isUserTyping,
                                isThinking: isWarmingModel,
                                isTalking: isStreamingReply,
                                emotion: isUserTyping ? .curious : .happy
                            ),
                            framing: .fullBody
                        )
                        .frame(width: 148, height: 148)
                    } else {
                        PersonaAvatarBadge(
                            name: persona.name,
                            accentHex: persona.accentHex,
                            size: 64
                        )
                    }

                    VStack(spacing: 4) {
                        Text(persona.name)
                            .font(AdibasaTheme.displayTitle(24))
                            .foregroundStyle(AdibasaTheme.brandBrown)

                        Text("\(persona.age) thn • \(persona.origin)")
                            .font(AdibasaTheme.caption(13))
                            .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.68))
                    }

                    Text(persona.role.prefix(1).uppercased() + persona.role.dropFirst())
                        .font(AdibasaTheme.bodyMedium(14))
                        .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.9))
                        .multilineTextAlignment(.center)

                    if !persona.interestTags.isEmpty {
                        FlowTagLayout(tags: Array(persona.interestTags.prefix(4)))
                    }

                    HStack(spacing: 10) {
                        AdibasaTagPill(
                            text: appState.personaStore.vibeBadge(for: persona),
                            icon: "sparkles",
                            tint: AdibasaTheme.brandGreen
                        )

                        AdibasaTagPill(
                            text: appState.modelManager.state.isReady ? "AI Offline Siap" : "Perlu Unduh AI",
                            icon: appState.modelManager.state.isReady ? "cpu.fill" : "arrow.down.circle",
                            tint: appState.modelManager.state.isReady ? AdibasaTheme.brandGreenDark : AdibasaTheme.bronze
                        )
                    }
                    .padding(.top, 2)
                }
                .frame(maxWidth: .infinity)
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("Coba mulai ngobrol:")
                    .font(AdibasaTheme.caption(13))
                    .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.7))
                    .padding(.horizontal, 4)

                ForEach(appState.personaStore.starterPrompts(for: persona), id: \.self) { prompt in
                    Button {
                        Haptics.light()
                        sendMessage(prompt)
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "sparkles")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(AdibasaTheme.brandGreen)
                            Text(prompt)
                                .font(AdibasaTheme.bodyMedium(14))
                                .foregroundStyle(AdibasaTheme.brandBrown)
                                .multilineTextAlignment(.leading)
                            Spacer()
                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.45))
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
    }

    // MARK: - Composer Bar

    private var composerBar: some View {
        HStack(alignment: .bottom, spacing: 10) {
            TextField("Tulis pesen nganggo Ngoko Arekan...", text: $draftText, axis: .vertical)
                .font(AdibasaTheme.body(16))
                .foregroundStyle(AdibasaTheme.brandBrown)
                .lineLimit(1...4)
                .focused($isComposerFocused)
                .padding(.vertical, 10)
                .padding(.leading, 14)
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
                        .foregroundStyle(.white)
                        .frame(width: 36, height: 36)
                        .background(Circle().fill(AdibasaTheme.destructive))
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
                        .foregroundStyle(.white)
                        .frame(width: 36, height: 36)
                        .background(
                            Circle().fill(canSend ? AdibasaTheme.brandGreen : AdibasaTheme.outlineTan.opacity(0.55))
                        )
                }
                .disabled(!canSend)
                .padding(5)
                .accessibilityLabel("Kirim pesan")
            }
        }
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 24))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(AdibasaTheme.outlineTan.opacity(0.35), lineWidth: 0.75)
        )
    }

    // MARK: - Actions

    private func consumePendingDraftIfNeeded() {
        if let pending = appState.pendingChatDraft, !pending.isEmpty {
            draftText = pending
            appState.pendingChatDraft = nil
            isComposerFocused = true
        }
    }

    private func sendMessage(_ rawText: String) {
        let trimmed = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isGenerating else { return }

        guard let modelURL = appState.modelManager.installedModelURL else {
            errorBanner = "Unduh Asisten AI dhisik supaya bisa ngobrol offline ing perangkatmu."
            onOpenModelManager()
            return
        }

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
                    settings: settings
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
                    errorBanner = error.localizedDescription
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
                            .font(AdibasaTheme.caption(13))
                            .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.65))
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 11)
                    .background(bubbleBackground)
                } else {
                    Text(tappableAttributedText)
                        .font(AdibasaTheme.body(15.5))
                        .tint(isUser ? .white : AdibasaTheme.brandBrown)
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
                .fill(AdibasaTheme.brandGreen.gradient)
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
            segment.foregroundColor = isUser ? .white : AdibasaTheme.brandBrown

            if !isUser, let clean = token.normalizedWord,
               let encoded = clean.addingPercentEncoding(withAllowedCharacters: .urlHostAllowed),
               let url = URL(string: "adibasa-word://\(encoded)") {
                segment.link = url
                if dictionaryStore.containsWord(clean) {
                    segment.underlineStyle = Text.LineStyle(pattern: .dot, color: AdibasaTheme.brandGreen.opacity(0.45))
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
    var id: String { word }
}

private struct FlowTagLayout: View {
    let tags: [String]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(tags, id: \.self) { tag in
                    Text(tag)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(AdibasaTheme.brandBrown.opacity(0.78))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(
                            Capsule(style: .continuous)
                                .fill(AdibasaTheme.surfaceCream.opacity(0.85))
                        )
                }
            }
        }
    }
}
