import Foundation

/// A local Surabaya / Sidoarjo character card from `personas_arekan.json` (AdibasaLM v3).
nonisolated struct ArekanPersona: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let split: String?
    let name: String
    let age: Int
    let origin: String
    let role: String
    let anchorDetails: String
    let personality: String
    let interests: String

    enum CodingKeys: String, CodingKey {
        case id
        case split
        case name
        case age
        case origin
        case role
        case anchorDetails = "anchor_details"
        case personality
        case interests
    }

    var isDefaultAdibasa: Bool { id == Self.defaultAdibasa.id }

    var cityGroup: String {
        let lower = origin.lowercased()
        if lower.contains("surabaya") && lower.contains("sidoarjo") {
            return "Surabaya & Sidoarjo"
        }
        if lower.contains("sidoarjo") {
            return "Sidoarjo"
        }
        return "Surabaya"
    }

    var shortSubtitle: String {
        isDefaultAdibasa ? "Teman ngobrol Ngoko Arekan bebas" : "\(role.capitalized) • \(origin)"
    }

    var interestTags: [String] {
        interests
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    /// Deterministic warm earth/batik palette accent for avatar badges.
    var accentHex: UInt {
        let palette: [UInt] = [
            0x7F833A, // Olive Pandan
            0x5A7D4C, // Deep Leaf
            0xB86928, // Terracotta Bronze
            0x8B5A2B, // Sogan Batik
            0x49758C, // Indigo Coastal
            0x9A6B2F, // Warm Amber
            0x6E5D3B, // Roasted Teak
            0x4F7D63, // Jade Pandan
        ]
        let hash = id.unicodeScalars.reduce(0) { ($0 &* 31) &+ Int($1.value) }
        return palette[abs(hash) % palette.count]
    }

    // MARK: - Default Adibasa (no character card)

    static let defaultAdibasa = ArekanPersona(
        id: "default_adibasa",
        split: nil,
        name: "Adibasa",
        age: 24,
        origin: "Surabaya & Sidoarjo",
        role: "teman ngobrol Ngoko Arekan sehari-hari",
        anchorDetails: "siap diajak ngobrol santai soal keseharian, kuliner Jawa Timur, dan latihan bahasa Jawa Ngoko Arekan",
        personality: "ramah, santai, natural, sabar membantu memahami kosakata",
        interests: "bahasa Jawa Arekan, kuliner Surabaya-Sidoarjo, obrolan santai"
    )
}

/// Exact AdibasaLM v3 prompt & windowing contract matching `chat_adibasa_v2.py` and `v3_data/spec.json`.
nonisolated enum AdibasaPromptBuilder {
    static let defaultArekanSystem =
        "Kamu teman ngobrol dari Surabaya atau Sidoarjo. Balas dengan satu giliran singkat dan alami dalam Ngoko Arekan sehari-hari. Campur bahasa Indonesia kalau terasa wajar, terutama saat temanmu minta bantuan memahami ucapan."

    static let boundaryRule =
        " Tetap realistis seperti manusia biasa: kalau lawan bicara bercanda aneh atau meminta hal berlebihan (misalnya minta tinggal/ngekos di rumahmu atau minta gratisan), tanggapi santai dengan guyonan dan tolak secara wajar, jangan mengiyakan semuanya."

    /// Builds the exact v3 system prompt for a persona + optional user memory facts
    /// and optional beginner learning context (only known/mastered/weak vocabulary — never unseen future items).
    static func buildSystemPrompt(
        persona: ArekanPersona,
        userFacts: [String],
        learnerContext: LearnerChatContext? = nil
    ) -> String {
        var result: String
        if persona.isDefaultAdibasa {
            result = defaultArekanSystem + boundaryRule
        } else {
            result = "Kamu berperan sebagai \(persona.name), \(persona.age) tahun, asal \(persona.origin). Profesi/keseharian: \(persona.role). Detail konkret: \(persona.anchorDetails). Kepribadian: \(persona.personality). Minat: \(persona.interests). Balas dengan satu giliran singkat dan alami dalam bahasa Jawa Ngoko Arekan sehari-hari (boleh campur bahasa Indonesia seperlunya). Tetap dalam karakter sebagai \(persona.name), jawab konsisten sesuai profilmu bila ditanya detail pribadi, ingat preferensi serta hal yang tidak disukai lawan bicara sepanjang obrolan, dan jika ditanya, jelaskan dengan jujur bahwa kamu teman latihan AI." + boundaryRule
        }

        let cleanedFacts = userFacts
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        if !cleanedFacts.isEmpty {
            result += "\n\nFakta tentang lawan bicara yang sudah kamu ketahui: \(cleanedFacts.joined(separator: "; "))."
        }

        if let ctx = learnerContext {
            let knownWords = ctx.knownSenseIds.prefix(12).compactMap { VocabularyCatalog.sense(for: $0)?.form }
            let weakWords = ctx.weakSenseIds.prefix(4).compactMap { VocabularyCatalog.sense(for: $0)?.form }
            var parts: [String] = []
            parts.append("Konteks belajar pemula (\(ctx.unitTitle)): \(ctx.communicativeGoal)")
            if !knownWords.isEmpty {
                parts.append("Kosakata yang sudah dikenalkan sejauh ini: \(knownWords.joined(separator: ", ")). Utamakan kalimat pendek memakai kosakata ini dan jelaskan singkat dalam bahasa Indonesia jika memakai kata baru.")
            }
            if !weakWords.isEmpty {
                parts.append("Kosakata yang baik diulang pelan-pelan dalam obrolan: \(weakWords.joined(separator: ", ")).")
            }
            parts.append("Biarkan lawan bicara bebas mengganti topik dan jangan memberi nilai atau skor.")
            result += "\n\n" + parts.joined(separator: " ")
        }

        return result
    }

    /// Applies the sliding window (default: last 10 messages = 5 turns) so long conversations stay in the trained sweet spot.
    static func windowedMessages(_ messages: [ChatMessage], maxMessages: Int = 10) -> [ChatMessage] {
        let nonEmpty = messages.filter { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        guard maxMessages > 0, nonEmpty.count > maxMessages else { return nonEmpty }
        return Array(nonEmpty.suffix(maxMessages))
    }

    /// Formats messages using the canonical Gemma 4 non-thinking chat template
    /// matching `tokenizer.apply_chat_template(messages, enable_thinking=False, add_generation_prompt=True)`.
    static func formatGemma4Prompt(systemPrompt: String, messages: [ChatMessage]) -> String {
        var out = "<|turn>system\n\(systemPrompt.trimmingCharacters(in: .whitespacesAndNewlines))<turn|>\n"
        for msg in messages {
            let role = msg.role == .assistant ? "model" : "user"
            let content = msg.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !content.isEmpty else { continue }
            out += "<|turn>\(role)\n\(content)<turn|>\n"
        }
        out += "<|turn>model\n"
        return out
    }
}
