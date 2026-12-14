import Foundation

/// Loads the 4 curated Surabaya/Sidoarjo character cards from `personas_arekan.json`
/// and provides natural Ngoko Arekan starter prompts and vibe labels for each.
@Observable
final class PersonaStore {
    private(set) var personas: [ArekanPersona] = []
    private(set) var selectedPersonaId: String

    private let defaults: UserDefaults
    private let selectedKey = "adibasa.v2.selectedPersonaId"

    init(defaults: UserDefaults = .standard, bundle: Bundle = .main) {
        self.defaults = defaults
        self.selectedPersonaId = defaults.string(forKey: selectedKey) ?? "char_wulan"
        loadFromBundle(bundle)
    }

    var allOptions: [ArekanPersona] {
        personas.isEmpty ? [ArekanPersona.defaultAdibasa] : personas
    }

    var selectedPersona: ArekanPersona {
        allOptions.first(where: { $0.id == selectedPersonaId }) ?? allOptions.first ?? .defaultAdibasa
    }

    func selectPersona(_ persona: ArekanPersona) {
        selectedPersonaId = persona.id
        defaults.set(persona.id, forKey: selectedKey)
    }

    func persona(for id: String) -> ArekanPersona {
        allOptions.first(where: { $0.id == id }) ?? .defaultAdibasa
    }

    func loadFromBundle(_ bundle: Bundle = .main) {
        let url =
            bundle.url(forResource: "personas_arekan", withExtension: "json", subdirectory: "Resources/Data")
            ?? bundle.url(forResource: "personas_arekan", withExtension: "json", subdirectory: "Data")
            ?? bundle.url(forResource: "personas_arekan", withExtension: "json")

        guard let url,
              let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode([ArekanPersona].self, from: data) else {
            return
        }
        self.personas = decoded
        if !decoded.contains(where: { $0.id == selectedPersonaId }), let first = decoded.first {
            selectedPersonaId = first.id
            defaults.set(first.id, forKey: selectedKey)
        }
    }

    /// Short vibe label highlighting each character's distinct conversational style.
    func vibeBadge(for persona: ArekanPersona) -> String {
        switch persona.id {
        case "char_wulan": return "Ramah Pemula"
        case "char_bima": return "Santai & Warkop"
        case "char_hendra_k": return "Kuliner & Bola"
        case "char_sinta": return "Cerita & Kafe"
        default: return "Ngoko Arekan"
        }
    }

    /// Persona-tailored starter prompts in authentic Ngoko Arekan so users can jump straight into chat.
    func starterPrompts(for persona: ArekanPersona) -> [String] {
        switch persona.id {
        case "char_wulan":
            return [
                "Mbak Wulan, ajari aku sapaan Ngoko Arekan sing gampang kanggo pemula dong.",
                "Lontong balap sing enak daerah Sidoarjo nang ndi yo, Mbak?",
                "Tanaman hias sing gampang dirawat nang teras opo yo?",
            ]
        case "char_bima":
            return [
                "Rek, lagi nang warkop Cak Har ta? Piye skripsimu?",
                "Malam iki push rank ML yuk, kowe biasa nganggo hero opo?",
                "Suroboyo sore iki panas banget, enak ngopi nang ndi yo?",
            ]
        case "char_hendra_k":
            return [
                "Cak Rudi, warung penyetan rame ta bengi iki? Pesen lele goreng karo sambel terasi!",
                "Nanti bengi Persebaya main, prediksimu menang piro Cak?",
                "Rahasia sambel terasi ulek dadakan sing mantep opo, Cak?",
            ]
        case "char_sinta":
            return [
                "Mbak, rekomendasi kafe enak buat kerja nang daerah Merr dong!",
                "Lagi nonton drakor opo saiki? Aku butuh tontonan santai.",
                "Pengen ayam geprek sing pedes banget, enake pesen nang ndi?",
            ]
        default:
            return [
                "Halo rek! Piye kabare dino iki?",
                "Ajari aku sapaan khas Suroboyo sing akrab dong.",
                "Lagi bingung arep mangan opo bengi iki, enake opo yo?",
            ]
        }
    }
}
