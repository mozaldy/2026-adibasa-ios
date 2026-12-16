import Foundation
import llama

/// Errors thrown by the on-device `AdibasaLM v3` llama.cpp runtime.
nonisolated enum AdibasaLMError: LocalizedError, Sendable {
    case modelNotFound(String)
    case failedToLoadModel
    case failedToCreateContext
    case tokenizationFailed
    case decodeFailed(Int32)
    case cancelled

    var errorDescription: String? {
        switch self {
        case .modelNotFound:
            return "Data asisten AI belum tersedia di perangkatmu."
        case .failedToLoadModel:
            return "Gagal menyiapkan asisten AI di perangkat. Coba ulangi sebentar lagi."
        case .failedToCreateContext:
            return "Memori perangkat sedang penuh. Coba tutup aplikasi lain lalu ulangi."
        case .tokenizationFailed:
            return "Gagal memproses pesanmu. Coba kirim ulang."
        case .decodeFailed:
            return "Balasan terhenti sementara. Coba mulai obrolan baru."
        case .cancelled:
            return "Balasan dihentikan."
        }
    }
}

/// Actor-isolated on-device inference engine wrapping `llama.xcframework` for `AdibasaLM v3`
/// (pruned Gemma 4 2.5B, IQ4_XS + PLE4, 57,344-token trilingual vocab).
actor AdibasaLMEngine {
    private var model: OpaquePointer?
    private var context: OpaquePointer?
    private var loadedModelPath: String?
    private var loadedContextLength: Int32 = 2048
    private var isBackendInitialized = false
    private var isGenerating = false
    private var shouldCancelGeneration = false

    deinit {
        if let context { llama_free(context) }
        if let model { llama_model_free(model) }
    }

    var isLoaded: Bool {
        model != nil && context != nil
    }

    func ensureLoaded(modelURL: URL, contextLength: Int32 = 2048) throws {
        if model != nil, context != nil,
           loadedModelPath == modelURL.path,
           loadedContextLength == contextLength {
            return
        }

        unload(cancellingGeneration: false)

        guard FileManager.default.fileExists(atPath: modelURL.path) else {
            throw AdibasaLMError.modelNotFound(modelURL.lastPathComponent)
        }

        if !isBackendInitialized {
            llama_backend_init()
            isBackendInitialized = true
        }

        var modelParams = llama_model_default_params()
        #if targetEnvironment(simulator)
        // Use Apple Silicon CPU + Accelerate BLAS on iOS Simulator for 100% stability
        modelParams.n_gpu_layers = 0
        #else
        // Offload all layers to Apple Metal GPU on physical iPhones
        modelParams.n_gpu_layers = 99
        #endif

        guard let loadedModel = llama_model_load_from_file(modelURL.path, modelParams) else {
            throw AdibasaLMError.failedToLoadModel
        }

        var ctxParams = llama_context_default_params()
        ctxParams.n_ctx = UInt32(max(512, contextLength))
        ctxParams.n_batch = 512
        ctxParams.n_ubatch = 256
        let threadCount = Int32(max(2, min(6, ProcessInfo.processInfo.activeProcessorCount - 1)))
        ctxParams.n_threads = threadCount
        ctxParams.n_threads_batch = threadCount
        ctxParams.no_perf = true

        guard let loadedContext = llama_init_from_model(loadedModel, ctxParams) else {
            llama_model_free(loadedModel)
            throw AdibasaLMError.failedToCreateContext
        }

        self.model = loadedModel
        self.context = loadedContext
        self.loadedModelPath = modelURL.path
        self.loadedContextLength = contextLength
    }

    func unload(cancellingGeneration: Bool = true) {
        if cancellingGeneration {
            shouldCancelGeneration = true
        }
        if let context {
            llama_free(context)
            self.context = nil
        }
        if let model {
            llama_model_free(model)
            self.model = nil
        }
        loadedModelPath = nil
    }

    func cancelCurrentGeneration() {
        shouldCancelGeneration = true
    }

    /// Streams a reply from `AdibasaLM v3` using the exact v3 system prompt, sliding 10-message window,
    /// canonical Gemma 4 non-thinking chat template, and sampling parameters.
    func streamReply(
        modelURL: URL,
        persona: ArekanPersona,
        userFacts: [String],
        conversationHistory: [ChatMessage],
        settings: GenerationSettings,
        learnerContext: LearnerChatContext? = nil
    ) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    try self.runGeneration(
                        modelURL: modelURL,
                        persona: persona,
                        userFacts: userFacts,
                        conversationHistory: conversationHistory,
                        settings: settings,
                        learnerContext: learnerContext,
                        onToken: { chunk in
                            continuation.yield(chunk)
                        }
                    )
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { @Sendable _ in
                task.cancel()
                Task { await self.cancelCurrentGeneration() }
            }
        }
    }

    private func runGeneration(
        modelURL: URL,
        persona: ArekanPersona,
        userFacts: [String],
        conversationHistory: [ChatMessage],
        settings: GenerationSettings,
        learnerContext: LearnerChatContext?,
        onToken: (String) -> Void
    ) throws {
        shouldCancelGeneration = false
        isGenerating = true
        defer { isGenerating = false }

        try ensureLoaded(modelURL: modelURL, contextLength: settings.contextLength)

        guard let model, let ctx = context, let vocab = llama_model_get_vocab(model) else {
            throw AdibasaLMError.failedToCreateContext
        }

        // Clear KV cache for clean sliding-window evaluation
        if let mem = llama_get_memory(ctx) {
            llama_memory_clear(mem, true)
        }

        // 1. Build exact v3 system prompt + learner context + sliding window + canonical Gemma 4 non-thinking prompt
        let systemPrompt = AdibasaPromptBuilder.buildSystemPrompt(
            persona: persona,
            userFacts: userFacts,
            learnerContext: learnerContext
        )
        let windowed = AdibasaPromptBuilder.windowedMessages(
            conversationHistory,
            maxMessages: settings.contextWindowMessages
        )
        let prompt = AdibasaPromptBuilder.formatGemma4Prompt(systemPrompt: systemPrompt, messages: windowed)

        // 2. Tokenize prompt (add_special: true for BOS, parse_special: true for <|turn> / <turn|>)
        let tokens = try tokenize(prompt, vocab: vocab)
        guard !tokens.isEmpty else {
            throw AdibasaLMError.tokenizationFailed
        }

        let maxCtx = Int(settings.contextLength)
        let maxPromptTokens = max(128, maxCtx - settings.maxTokens - 8)
        let promptTokens: [llama_token]
        if tokens.count > maxPromptTokens {
            // Preserve BOS + tail so context never overflows
            promptTokens = [tokens[0]] + Array(tokens.suffix(maxPromptTokens - 1))
        } else {
            promptTokens = tokens
        }

        // 3. Prefill prompt in batches using modern llama_batch_ext + llama_process
        guard let batch = llama_batch_ext_init(ctx) else {
            throw AdibasaLMError.decodeFailed(-1)
        }
        defer { llama_batch_ext_free(batch) }

        let chunkSize = 256
        var offset = 0
        while offset < promptTokens.count {
            if shouldCancelGeneration || Task.isCancelled {
                throw AdibasaLMError.cancelled
            }
            let end = min(offset + chunkSize, promptTokens.count)
            llama_batch_ext_clear(batch)
            for i in offset..<end {
                let idx = llama_batch_ext_add_token(batch, 0, promptTokens[i])
                var pos = llama_pos(i)
                llama_batch_ext_set_pos(batch, idx, &pos)
                let needsLogits = (i == promptTokens.count - 1)
                llama_batch_ext_set_output_logits(batch, idx, needsLogits)
            }
            let rc = llama_process(ctx, LLAMA_PROCESS_TYPE_DECODE, batch)
            if rc != 0 {
                throw AdibasaLMError.decodeFailed(rc)
            }
            offset = end
        }

        // 4. Configure sampler chain: repeat_penalty -> top_p -> temp -> dist
        let chainParams = llama_sampler_chain_default_params()
        guard let sampler = llama_sampler_chain_init(chainParams) else {
            throw AdibasaLMError.decodeFailed(-2)
        }
        defer { llama_sampler_free(sampler) }

        let vocabSize = llama_vocab_n_tokens(vocab)
        llama_sampler_chain_add(
            sampler,
            llama_sampler_init_penalties(vocabSize, 64, settings.repeatPenalty, 0.0, 0.0)
        )
        llama_sampler_chain_add(sampler, llama_sampler_init_top_p(settings.topP, 1))
        if settings.temperature <= 0.01 {
            llama_sampler_chain_add(sampler, llama_sampler_init_greedy())
        } else {
            llama_sampler_chain_add(sampler, llama_sampler_init_temp(settings.temperature))
            llama_sampler_chain_add(sampler, llama_sampler_init_dist(UInt32.random(in: 1...UInt32.max)))
        }

        // 5. Autoregressive token streaming loop
        var curPos = promptTokens.count
        var pendingUTF8: [UInt8] = []
        var emittedSoFar = ""
        let stopMarkers = ["<turn|>", "<eos>", "<end_of_turn>"]

        for _ in 0..<settings.maxTokens {
            if shouldCancelGeneration || Task.isCancelled {
                break
            }
            if curPos >= maxCtx - 2 {
                break
            }

            let nextToken = llama_sampler_sample(sampler, ctx, -1)
            if llama_vocab_is_eog(vocab, nextToken) {
                break
            }

            let pieceBytes = tokenToBytes(nextToken, vocab: vocab)
            if !pieceBytes.isEmpty {
                pendingUTF8.append(contentsOf: pieceBytes)
                if let decoded = decodeCompleteUTF8Prefix(&pendingUTF8), !decoded.isEmpty {
                    emittedSoFar.append(decoded)
                    // Guard against raw stop marker strings leaking into output
                    if let stopMarker = stopMarkers.first(where: { emittedSoFar.contains($0) }) {
                        let cleaned = decoded.replacingOccurrences(of: stopMarker, with: "")
                        if !cleaned.isEmpty {
                            onToken(cleaned)
                        }
                        break
                    }
                    onToken(decoded)
                }
            }

            llama_batch_ext_clear(batch)
            let idx = llama_batch_ext_add_token(batch, 0, nextToken)
            var pos = llama_pos(curPos)
            llama_batch_ext_set_pos(batch, idx, &pos)
            llama_batch_ext_set_output_logits(batch, idx, true)

            let rc = llama_process(ctx, LLAMA_PROCESS_TYPE_DECODE, batch)
            if rc != 0 {
                throw AdibasaLMError.decodeFailed(rc)
            }
            curPos += 1
        }

        if !pendingUTF8.isEmpty {
            let tail = String(decoding: pendingUTF8, as: UTF8.self)
            if !tail.isEmpty {
                onToken(tail)
            }
        }
    }

    private func tokenize(_ text: String, vocab: OpaquePointer) throws -> [llama_token] {
        let utf8 = Array(text.utf8)
        let maxCount = Int32(utf8.count + 64)
        var buffer = [llama_token](repeating: 0, count: Int(maxCount))

        let count: Int32 = utf8.withUnsafeBytes { rawBuf in
            let ptr = rawBuf.bindMemory(to: CChar.self).baseAddress
            return llama_tokenize(vocab, ptr, Int32(utf8.count), &buffer, maxCount, true, true)
        }

        if count < 0 {
            let needed = Int(-count)
            buffer = [llama_token](repeating: 0, count: needed)
            let retry: Int32 = utf8.withUnsafeBytes { rawBuf in
                let ptr = rawBuf.bindMemory(to: CChar.self).baseAddress
                return llama_tokenize(vocab, ptr, Int32(utf8.count), &buffer, Int32(needed), true, true)
            }
            guard retry >= 0 else { throw AdibasaLMError.tokenizationFailed }
            return Array(buffer.prefix(Int(retry)))
        }

        return Array(buffer.prefix(Int(count)))
    }

    private func tokenToBytes(_ token: llama_token, vocab: OpaquePointer) -> [UInt8] {
        var buf = [CChar](repeating: 0, count: 64)
        var n = llama_token_to_piece(vocab, token, &buf, Int32(buf.count), 0, false)
        if n < 0 {
            buf = [CChar](repeating: 0, count: Int(-n) + 1)
            n = llama_token_to_piece(vocab, token, &buf, Int32(buf.count), 0, false)
        }
        guard n > 0 else { return [] }
        return buf.prefix(Int(n)).map { UInt8(bitPattern: $0) }
    }

    /// Consumes the longest valid UTF-8 prefix from `bytes` so multi-byte characters/emojis never garble.
    private func decodeCompleteUTF8Prefix(_ bytes: inout [UInt8]) -> String? {
        if let str = String(bytes: bytes, encoding: .utf8) {
            bytes.removeAll(keepingCapacity: true)
            return str
        }
        // Try trimming up to 3 trailing incomplete UTF-8 continuation bytes
        for trim in 1...min(3, bytes.count) {
            let prefixCount = bytes.count - trim
            guard prefixCount > 0 else { break }
            let slice = Array(bytes.prefix(prefixCount))
            if let str = String(bytes: slice, encoding: .utf8) {
                bytes.removeFirst(prefixCount)
                return str
            }
        }
        return nil
    }
}
