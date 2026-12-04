import Foundation

nonisolated enum PersonaCharacter: String, CaseIterable, Codable, Identifiable, Hashable, Sendable {
    case adi = "Adi"
    case rasonk = "Rasonk"
    case king = "King"

    var id: String { rawValue }
    var displayName: String { rawValue }
    var assetName: String { "Personas/\(rawValue)" }

    var tagline: String {
        switch self {
        case .adi: return "Petualang sing ceria"
        case .rasonk: return "Kanca sing kendel"
        case .king: return "Juara basa Jawa"
        }
    }

    init(fromFirestoreString raw: String?) {
        guard let raw, let value = PersonaCharacter(rawValue: raw) else {
            self = .adi
            return
        }
        self = value
    }
}

/// Firestore-compatible user document model (`users/{uid}`).
nonisolated struct AppUser: Codable, Hashable, Identifiable, Sendable {
    var id: String { uid }

    let uid: String
    var email: String?
    var displayName: String
    var isAnonymous: Bool
    var createdAt: Date
    var lastLoginAt: Date
    var isAdmin: Bool
    var personaCharacter: PersonaCharacter
    var progress: UserProgress

    enum CodingKeys: String, CodingKey {
        case uid
        case email
        case displayName = "display_name"
        case isAnonymous = "is_anonymous"
        case createdAt = "created_at"
        case lastLoginAt = "last_login_at"
        case isAdmin = "is_admin"
        case personaCharacter = "persona_character"
        case progress
    }

    init(
        uid: String,
        email: String? = nil,
        displayName: String = "Petualang",
        isAnonymous: Bool = true,
        createdAt: Date = Date(),
        lastLoginAt: Date = Date(),
        isAdmin: Bool = false,
        personaCharacter: PersonaCharacter = .adi,
        progress: UserProgress = UserProgress()
    ) {
        self.uid = uid
        self.email = email
        self.displayName = displayName
        self.isAnonymous = isAnonymous
        self.createdAt = createdAt
        self.lastLoginAt = lastLoginAt
        self.isAdmin = isAdmin
        self.personaCharacter = personaCharacter
        self.progress = progress
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.uid = try c.decode(String.self, forKey: .uid)
        self.email = try c.decodeIfPresent(String.self, forKey: .email)
        self.displayName = try c.decodeIfPresent(String.self, forKey: .displayName) ?? "Petualang"
        self.isAnonymous = try c.decodeIfPresent(Bool.self, forKey: .isAnonymous) ?? false
        self.createdAt = try c.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
        self.lastLoginAt = try c.decodeIfPresent(Date.self, forKey: .lastLoginAt) ?? Date()
        self.isAdmin = try c.decodeIfPresent(Bool.self, forKey: .isAdmin) ?? false
        let rawPersona = try c.decodeIfPresent(String.self, forKey: .personaCharacter)
        self.personaCharacter = PersonaCharacter(fromFirestoreString: rawPersona)
        self.progress = try c.decodeIfPresent(UserProgress.self, forKey: .progress) ?? UserProgress()
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(uid, forKey: .uid)
        try c.encodeIfPresent(email, forKey: .email)
        try c.encode(displayName, forKey: .displayName)
        try c.encode(isAnonymous, forKey: .isAnonymous)
        try c.encode(createdAt, forKey: .createdAt)
        try c.encode(lastLoginAt, forKey: .lastLoginAt)
        try c.encode(isAdmin, forKey: .isAdmin)
        try c.encode(personaCharacter.rawValue, forKey: .personaCharacter)
        try c.encode(progress, forKey: .progress)
    }

    static func guest() -> AppUser {
        AppUser(
            uid: "local-guest",
            email: nil,
            displayName: "Petualang",
            isAnonymous: true,
            personaCharacter: .adi,
            progress: UserProgress()
        )
    }
}
