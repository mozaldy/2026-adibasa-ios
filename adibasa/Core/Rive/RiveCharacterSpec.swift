import Foundation

/// Emotion indices defined by the shared `ChatStateMachine` across all 7 rigged Adibasa `.riv` files.
nonisolated enum RiveEmotion: Double, CaseIterable, Hashable, Sendable {
    case neutral = 0
    case happy = 1
    case laugh = 2
    case curious = 3
    case surprised = 4
}

/// Live animation state driven into `ChatStateMachine`.
/// Priority inside the state machine when flags overlap: `isTalking` > `isThinking` > `isListening` > idle.
nonisolated struct RiveCharacterState: Equatable, Hashable, Sendable {
    var isListening: Bool = false
    var isThinking: Bool = false
    var isTalking: Bool = false
    var emotion: RiveEmotion = .neutral

    static let idle = RiveCharacterState()
    static let happy = RiveCharacterState(emotion: .happy)
    static let celebrating = RiveCharacterState(emotion: .laugh)
    static let curious = RiveCharacterState(emotion: .curious)
}

/// Complete registry of all 7 rigged `.riv` characters shipped in `adibasa/Resources/Rive/`.
nonisolated enum RiveCharacterAsset: String, CaseIterable, Identifiable, Hashable, Sendable {
    // App Mascots
    case adi
    case rasonk
    case king

    // Ngobrol Chat Personas
    case wulan
    case bima
    case cakRudi = "cak_rudi"
    case sinta

    var id: String { rawValue }

    var resourceName: String { rawValue }

    var artboardName: String {
        switch self {
        case .adi: return "Adi"
        case .rasonk: return "Rasonk"
        case .king: return "King"
        case .wulan: return "Wulan"
        case .bima: return "Bima"
        case .cakRudi: return "CakRudi"
        case .sinta: return "Sinta"
        }
    }

    var stateMachineName: String { "ChatStateMachine" }

    var displayName: String {
        switch self {
        case .adi: return "Adi"
        case .rasonk: return "Rasonk"
        case .king: return "King"
        case .wulan: return "Wulan"
        case .bima: return "Bima"
        case .cakRudi: return "Cak Rudi"
        case .sinta: return "Sinta"
        }
    }

    /// Resolves the bundled `.riv` URL regardless of whether Xcode flattened or nested `Resources/Rive/`.
    func bundleURL(in bundle: Bundle = .main) -> URL? {
        bundle.url(forResource: resourceName, withExtension: "riv", subdirectory: "Resources/Rive")
            ?? bundle.url(forResource: resourceName, withExtension: "riv", subdirectory: "Rive")
            ?? bundle.url(forResource: resourceName, withExtension: "riv")
    }

    /// Maps a Profil / Belajar mascot to its rigged `.riv` asset.
    static func from(mascot: PersonaCharacter) -> RiveCharacterAsset {
        switch mascot {
        case .adi: return .adi
        case .rasonk: return .rasonk
        case .king: return .king
        }
    }

    /// Maps an `ArekanPersona` ID from `personas_arekan.json` to its rigged `.riv` asset.
    static func from(personaId: String) -> RiveCharacterAsset? {
        switch personaId {
        case "char_wulan": return .wulan
        case "char_bima": return .bima
        case "char_hendra_k": return .cakRudi
        case "char_sinta": return .sinta
        default: return nil
        }
    }

    static func from(persona: ArekanPersona) -> RiveCharacterAsset? {
        from(personaId: persona.id)
    }
}
