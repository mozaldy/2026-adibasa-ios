import Foundation

/// Emotion indices defined by the shared `ChatStateMachine` across all rigged Adibasa `.riv` files.
nonisolated enum RiveEmotion: Double, CaseIterable, Hashable, Sendable {
    case neutral = 0
    case happy = 1
    case laugh = 2
    case curious = 3
    case surprised = 4
}

/// Numeric journeyPose input in the bundled rigs. Chat uses the normal base pose.
nonisolated enum RiveJourneyPose: Int, Sendable {
    case normal = 0, walking = 1, riding = 2, waving = 3
}

/// Live animation state driven into `ChatStateMachine`.
/// Priority inside the state machine when flags overlap: `isTalking` > `isThinking` > `isListening` > idle.
nonisolated struct RiveCharacterState: Equatable, Hashable, Sendable {
    var isListening: Bool = false
    var isThinking: Bool = false
    var isTalking: Bool = false
    var emotion: RiveEmotion = .neutral
    var journeyPose: RiveJourneyPose = .normal
    var isSipping: Bool = false

    static let walking = RiveCharacterState(emotion: .happy, journeyPose: .walking)
    static let riding = RiveCharacterState(emotion: .happy, journeyPose: .riding)
    static let waving = RiveCharacterState(emotion: .happy, journeyPose: .waving)
    static let idle = RiveCharacterState()
    static let happy = RiveCharacterState(emotion: .happy)
    static let celebrating = RiveCharacterState(emotion: .laugh)
    static let curious = RiveCharacterState(emotion: .curious)
}

/// Unified dress-up mascot Rive specification (`adibasa/Resources/Rive/mascots.riv`).
/// Supports all 3 playable mascots (`Adi`, `Rasonk`, `King`), wardrobe styles, and live Data Binding colors.
nonisolated enum RiveMascotSpec {
    static let resourceName = "mascots"
    static let artboardName = "Mascot"
    static let stateMachineName = "ChatStateMachine"

    static func bundleURL(in bundle: Bundle = .main) -> URL? {
        bundle.url(forResource: resourceName, withExtension: "riv", subdirectory: "Resources/Rive")
            ?? bundle.url(forResource: resourceName, withExtension: "riv", subdirectory: "Rive")
            ?? bundle.url(forResource: resourceName, withExtension: "riv")
    }
}

/// Registry of the 4 rigged Ngobrol human persona `.riv` assets shipped in `adibasa/Resources/Rive/`.
nonisolated enum RiveCharacterAsset: String, CaseIterable, Identifiable, Hashable, Sendable {
    case wulan
    case bima
    case cakRudi = "cak_rudi"
    case sinta

    var id: String { rawValue }
    var resourceName: String { rawValue }

    var artboardName: String {
        switch self {
        case .wulan: return "Wulan"
        case .bima: return "Bima"
        case .cakRudi: return "CakRudi"
        case .sinta: return "Sinta"
        }
    }

    var stateMachineName: String { "ChatStateMachine" }

    var displayName: String {
        switch self {
        case .wulan: return "Wulan"
        case .bima: return "Bima"
        case .cakRudi: return "Cak Rudi"
        case .sinta: return "Sinta"
        }
    }

    /// Resolves the bundled `.riv` URL regardless of whether Xcode flattened or nested `Resources/Rive/`.
    func bundleURL(in bundle: Bundle = .main) -> URL? {
        Self.rigURL(resourceName, in: bundle)
    }

    static func rigURL(_ resourceName: String, in bundle: Bundle = .main) -> URL? {
        bundle.url(forResource: resourceName, withExtension: "riv", subdirectory: "Resources/Rive")
            ?? bundle.url(forResource: resourceName, withExtension: "riv", subdirectory: "Rive")
            ?? bundle.url(forResource: resourceName, withExtension: "riv")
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
