import Foundation

/// Loads the 24 concrete Surabaya/Sidoarjo character cards from `personas_arekan.json`
/// plus the default Adibasa companion, and provides natural starter prompts for each.
@Observable
final class PersonaStore {
    private(set) var personas: [ArekanPersona] = []
    private(set) var selectedPersonaId: String

    private let defaults: UserDefaults
    private let selectedKey = "adibasa.v2.selectedPersonaId"

    init(defaults: UserDefaults = .standard, bundle: Bundle = .main) {
        self.defaults = defaults
        self.selectedPersonaId = defaults.string(forKey: selectedKey) ?? "char_bima"
        loadFromBundle(bundle)
    }

    var allOptions: [ArekanPersona] {
        [ArekanPersona.defaultAdibasa] + personas
    }

    var selectedPersona: ArekanPersona {
        allOptions.first(where: { $0.id == selectedPersonaId }) ?? personas.first ?? .defaultAdibasa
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
        if !allOptions.contains(where: { $0.id == selectedPersonaId }), let first = decoded.first {
            selectedPersonaId = first.id
        }
    }

    /// Persona-tailored starter prompts in authentic Ngoko Arekan so users can jump straight into chat.
    func starterPrompts(for persona: ArekanPersona) -> [String] {
        switch persona.id {
        case "char_bima":
            return [
                "Rek, lagi nang warkop Cak Har ta? Piye skripsimu?",
                "Malam iki push rank ML yuk, kowe biasa nganggo hero opo?",
                "Suroboyo sore iki panas banget, enak ngopi nang ndi yo?",
            ]
        case "char_sinta":
            return [
                "Mbak, rekomendasi kafe enak buat kerja nang daerah Merr dong!",
                "Lagi nonton drakor opo saiki? Aku butuh tontonan santai.",
                "Pengen ayam geprek sing pedes banget, enake pesen nang ndi?",
            ]
        case "char_bagus":
            return [
                "Mas Bagus, kedai Seduh Santai bukak jam piro? Pengen ngopi Gayo.",
                "Kamis bengi iki sido main badminton nang GOR Delta ta?",
                "Aku lagi pengen ngrungokne band indie lokal, ono rekomendasi?",
            ]
        case "char_danang":
            return [
                "Cak Danang, bengkel rame ta dino iki? Motorku kok agak brebet.",
                "Nanti bengi Persebaya main, kowe nobar nang ndi Cak?",
                "Rawon sing paling mantep cedhak Wonokromo nang ndi yo?",
            ]
        case "char_wulan":
            return [
                "Mbak Wulan, ajari aku bedane basa Ngoko karo Krama sing simpel dong.",
                "Lontong balap sing enak daerah Sidoarjo nang ndi yo, Mbak?",
                "Tanaman hias sing gampang dirawat buat pemula opo yo?",
            ]
        default:
            if persona.isDefaultAdibasa {
                return [
                    "Halo rek! Piye kabare dino iki?",
                    "Ajari aku sapaan khas Suroboyo sing akrab dong.",
                    "Lagi bingung arep mangan opo bengi iki, enake opo yo?",
                ]
            }
            let firstInterest = persona.interestTags.first ?? "keseharianmu"
            return [
                "Halo \(persona.name)! Lagi sibuk opo dino iki?",
                "Ceritakno dong soal \(firstInterest), aku penasaran!",
                "Nang daerah \(persona.origin) enake nongkrong utawa mangan nang ndi?",
            ]
        }
    }
}
