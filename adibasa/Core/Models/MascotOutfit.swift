import Foundation
import SwiftUI

// MARK: - Wardrobe Styles (Exact `mascots.riv` ChatStateMachine indices)

nonisolated enum BajuStyle: Int, CaseIterable, Codable, Identifiable, Hashable, Sendable {
    case tanpaBaju = 0
    case kaosPolos = 1
    case kemejaBatik = 2
    case jerseySuroboyo = 3

    var id: Int { rawValue }

    var displayName: String {
        switch self {
        case .tanpaBaju: return "Tanpa Baju"
        case .kaosPolos: return "Kaos Polos"
        case .kemejaBatik: return "Kemeja Batik"
        case .jerseySuroboyo: return "Jersey Suroboyo"
        }
    }

    var shortTag: String {
        switch self {
        case .tanpaBaju: return "Polos"
        case .kaosPolos: return "Kaos"
        case .kemejaBatik: return "Batik"
        case .jerseySuroboyo: return "Jersey"
        }
    }
}

nonisolated enum CelanaStyle: Int, CaseIterable, Codable, Identifiable, Hashable, Sendable {
    case tanpaCelana = 0
    case celanaSantai = 1
    case sarungJawa = 2

    var id: Int { rawValue }

    var displayName: String {
        switch self {
        case .tanpaCelana: return "Tanpa Celana"
        case .celanaSantai: return "Celana Santai"
        case .sarungJawa: return "Sarung Jawa"
        }
    }
}

nonisolated enum SepatuStyle: Int, CaseIterable, Codable, Identifiable, Hashable, Sendable {
    case tanpaSepatu = 0
    case sneakers = 1
    case sandalKulit = 2

    var id: Int { rawValue }

    var displayName: String {
        switch self {
        case .tanpaSepatu: return "Tanpa Sepatu"
        case .sneakers: return "Sneakers"
        case .sandalKulit: return "Sandal Kulit"
        }
    }
}

// MARK: - Curated Swatches & Hex Utilities

nonisolated struct MascotColorSwatch: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let hex: String

    var rgb: UInt32 { MascotColorHex.rgb(from: hex) ?? 0xD32F2F }

    static let merah = MascotColorSwatch(id: "merah", name: "Merah", hex: "#D32F2F")
    static let biru = MascotColorSwatch(id: "biru", name: "Biru", hex: "#1565C0")
    static let hijau = MascotColorSwatch(id: "hijau", name: "Hijau", hex: "#2E7D32")
    static let hitam = MascotColorSwatch(id: "hitam", name: "Hitam", hex: "#2B2623")
    static let coklat = MascotColorSwatch(id: "coklat", name: "Coklat", hex: "#5A481B")
    static let putih = MascotColorSwatch(id: "putih", name: "Putih", hex: "#FAF5EC")
    static let terracotta = MascotColorSwatch(id: "terracotta", name: "Terakota", hex: "#C86442")
    static let emas = MascotColorSwatch(id: "emas", name: "Emas", hex: "#E6B800")
    static let pandan = MascotColorSwatch(id: "pandan", name: "Pandan", hex: "#7F833A")

    static let bajuSwatches: [MascotColorSwatch] = [
        .merah, .biru, .hijau, .hitam, .terracotta, .emas, .pandan, .putih,
    ]

    static let celanaSwatches: [MascotColorSwatch] = [
        .hitam, .biru, .coklat, .merah, .hijau, .pandan, .terracotta, .putih,
    ]

    static let sepatuSwatches: [MascotColorSwatch] = [
        .putih, .hitam, .coklat, .merah, .biru, .emas, .terracotta, .pandan,
    ]
}

nonisolated enum MascotColorHex {
    static func normalize(_ raw: String) -> String? {
        let cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")
            .uppercased()
        guard cleaned.count == 6, UInt32(cleaned, radix: 16) != nil else { return nil }
        return "#\(cleaned)"
    }

    static func rgb(from hex: String) -> UInt32? {
        guard let normalized = normalize(hex) else { return nil }
        return UInt32(normalized.dropFirst(), radix: 16)
    }

    static func hex(from rgb: UInt32) -> String {
        String(format: "#%06X", rgb & 0xFFFFFF)
    }

    static func swiftUIColor(from hex: String) -> SwiftUI.Color {
        let value = rgb(from: hex) ?? 0xD32F2F
        return SwiftUI.Color(
            red: Double((value >> 16) & 0xFF) / 255.0,
            green: Double((value >> 8) & 0xFF) / 255.0,
            blue: Double(value & 0xFF) / 255.0
        )
    }

    static func hex(from color: SwiftUI.Color) -> String {
        let uiColor = UIColor(color)
        var r: CGFloat = 0
        var g: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 0
        uiColor.getRed(&r, green: &g, blue: &b, alpha: &a)
        let ri = UInt32(max(0, min(255, Int((r * 255).rounded()))))
        let gi = UInt32(max(0, min(255, Int((g * 255).rounded()))))
        let bi = UInt32(max(0, min(255, Int((b * 255).rounded()))))
        return hex(from: (ri << 16) | (gi << 8) | bi)
    }

    /// Finds the closest legacy Android color key for backward-compatible Firestore writes.
    static func closestLegacyKey(for hex: String, candidates: [(key: String, hex: String)]) -> String {
        guard let target = rgb(from: hex), !candidates.isEmpty else {
            return candidates.first?.key ?? "hitam"
        }
        let tr = Int((target >> 16) & 0xFF)
        let tg = Int((target >> 8) & 0xFF)
        let tb = Int(target & 0xFF)

        var bestKey = candidates[0].key
        var bestDist = Int.max
        for candidate in candidates {
            guard let crgb = rgb(from: candidate.hex) else { continue }
            let dr = tr - Int((crgb >> 16) & 0xFF)
            let dg = tg - Int((crgb >> 8) & 0xFF)
            let db = tb - Int(crgb & 0xFF)
            let dist = dr * dr + dg * dg + db * db
            if dist < bestDist {
                bestDist = dist
                bestKey = candidate.key
            }
        }
        return bestKey
    }
}

// MARK: - Unified Mascot Outfit Model (Android + iOS Firestore Compatible)

nonisolated struct MascotOutfit: Codable, Equatable, Hashable, Sendable {
    var bajuStyle: BajuStyle = .tanpaBaju
    var bajuColorHex: String = MascotColorSwatch.merah.hex
    var celanaStyle: CelanaStyle = .tanpaCelana
    var celanaColorHex: String = MascotColorSwatch.hitam.hex
    var sepatuStyle: SepatuStyle = .tanpaSepatu
    var sepatuColorHex: String = MascotColorSwatch.putih.hex

    static let `default` = MascotOutfit()

    var bajuRGB: UInt32 { MascotColorHex.rgb(from: bajuColorHex) ?? 0xD32F2F }
    var celanaRGB: UInt32 { MascotColorHex.rgb(from: celanaColorHex) ?? 0x2B2623 }
    var sepatuRGB: UInt32 { MascotColorHex.rgb(from: sepatuColorHex) ?? 0xFAF5EC }

    // MARK: - Legacy Android Firestore Strings

    var legacyPersonaBaju: String {
        guard bajuStyle != .tanpaBaju else { return "tanpa baju" }
        return MascotColorHex.closestLegacyKey(for: bajuColorHex, candidates: [
            ("merah", MascotColorSwatch.merah.hex),
            ("biru", MascotColorSwatch.biru.hex),
            ("hijau", MascotColorSwatch.hijau.hex),
            ("hitam", MascotColorSwatch.hitam.hex),
        ])
    }

    var legacyPersonaCelana: String {
        guard celanaStyle != .tanpaCelana else { return "tanpa celana" }
        return MascotColorHex.closestLegacyKey(for: celanaColorHex, candidates: [
            ("celana hitam", MascotColorSwatch.hitam.hex),
            ("celana biru", MascotColorSwatch.biru.hex),
            ("celana coklat", MascotColorSwatch.coklat.hex),
            ("celana merah", MascotColorSwatch.merah.hex),
            ("celana hijau", MascotColorSwatch.hijau.hex),
        ])
    }

    var legacyPersonaSepatu: String {
        guard sepatuStyle != .tanpaSepatu else { return "tanpa sepatu" }
        return MascotColorHex.closestLegacyKey(for: sepatuColorHex, candidates: [
            ("putih", MascotColorSwatch.putih.hex),
            ("hitam", MascotColorSwatch.hitam.hex),
            ("coklat", MascotColorSwatch.coklat.hex),
            ("merah", MascotColorSwatch.merah.hex),
        ])
    }

    /// Firestore fields written to `users/{uid}` (preserves Android legacy keys + stores full Rive style & hex color).
    var firestoreFields: [String: Any] {
        [
            "persona_baju": legacyPersonaBaju,
            "persona_celana": legacyPersonaCelana,
            "persona_sepatu": legacyPersonaSepatu,
            "persona_baju_style": bajuStyle.rawValue,
            "persona_baju_color": bajuColorHex,
            "persona_celana_style": celanaStyle.rawValue,
            "persona_celana_color": celanaColorHex,
            "persona_sepatu_style": sepatuStyle.rawValue,
            "persona_sepatu_color": sepatuColorHex,
        ]
    }

    // MARK: - Decoding (supports both rich v2 fields & legacy Android strings)

    static func decode(
        legacyBaju: String?,
        legacyCelana: String?,
        legacySepatu: String?,
        bajuStyleRaw: Int?,
        bajuColorRaw: String?,
        celanaStyleRaw: Int?,
        celanaColorRaw: String?,
        sepatuStyleRaw: Int?,
        sepatuColorRaw: String?
    ) -> MascotOutfit {
        var outfit = MascotOutfit()

        // 1. Baju
        if let rawStyle = bajuStyleRaw, let style = BajuStyle(rawValue: rawStyle) {
            outfit.bajuStyle = style
        } else if let legacyBaju {
            let parsed = parseLegacyBaju(legacyBaju)
            outfit.bajuStyle = parsed.style
            if let hex = parsed.hex { outfit.bajuColorHex = hex }
        }
        if let rawHex = bajuColorRaw, let norm = MascotColorHex.normalize(rawHex) {
            outfit.bajuColorHex = norm
        }

        // 2. Celana
        if let rawStyle = celanaStyleRaw, let style = CelanaStyle(rawValue: rawStyle) {
            outfit.celanaStyle = style
        } else if let legacyCelana {
            let parsed = parseLegacyCelana(legacyCelana)
            outfit.celanaStyle = parsed.style
            if let hex = parsed.hex { outfit.celanaColorHex = hex }
        }
        if let rawHex = celanaColorRaw, let norm = MascotColorHex.normalize(rawHex) {
            outfit.celanaColorHex = norm
        }

        // 3. Sepatu
        if let rawStyle = sepatuStyleRaw, let style = SepatuStyle(rawValue: rawStyle) {
            outfit.sepatuStyle = style
        } else if let legacySepatu {
            let parsed = parseLegacySepatu(legacySepatu)
            outfit.sepatuStyle = parsed.style
            if let hex = parsed.hex { outfit.sepatuColorHex = hex }
        }
        if let rawHex = sepatuColorRaw, let norm = MascotColorHex.normalize(rawHex) {
            outfit.sepatuColorHex = norm
        }

        return outfit
    }

    private static func parseLegacyBaju(_ raw: String) -> (style: BajuStyle, hex: String?) {
        let lower = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if lower.isEmpty || lower == "tanpa baju" {
            return (.tanpaBaju, nil)
        }
        // Optional shorthand format: "batik:#2E7D32", "jersey:#1565C0", "kaos:#D32F2F"
        if lower.contains(":") {
            let parts = lower.split(separator: ":", maxSplits: 1).map(String.init)
            let style: BajuStyle = {
                if parts[0].contains("batik") { return .kemejaBatik }
                if parts[0].contains("jersey") { return .jerseySuroboyo }
                return .kaosPolos
            }()
            let hex = parts.count > 1 ? (MascotColorHex.normalize(parts[1]) ?? legacyColorHex(for: parts[1])) : nil
            return (style, hex)
        }
        return (.kaosPolos, legacyColorHex(for: lower))
    }

    private static func parseLegacyCelana(_ raw: String) -> (style: CelanaStyle, hex: String?) {
        let lower = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if lower.isEmpty || lower == "tanpa celana" {
            return (.tanpaCelana, nil)
        }
        if lower.contains(":") {
            let parts = lower.split(separator: ":", maxSplits: 1).map(String.init)
            let style: CelanaStyle = parts[0].contains("sarung") ? .sarungJawa : .celanaSantai
            let hex = parts.count > 1 ? (MascotColorHex.normalize(parts[1]) ?? legacyColorHex(for: parts[1])) : nil
            return (style, hex)
        }
        let style: CelanaStyle = lower.contains("sarung") ? .sarungJawa : .celanaSantai
        return (style, legacyColorHex(for: lower))
    }

    private static func parseLegacySepatu(_ raw: String) -> (style: SepatuStyle, hex: String?) {
        let lower = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if lower.isEmpty || lower == "tanpa sepatu" {
            return (.tanpaSepatu, nil)
        }
        if lower.contains(":") {
            let parts = lower.split(separator: ":", maxSplits: 1).map(String.init)
            let style: SepatuStyle = parts[0].contains("sandal") ? .sandalKulit : .sneakers
            let hex = parts.count > 1 ? (MascotColorHex.normalize(parts[1]) ?? legacyColorHex(for: parts[1])) : nil
            return (style, hex)
        }
        let style: SepatuStyle = lower.contains("sandal") ? .sandalKulit : .sneakers
        return (style, legacyColorHex(for: lower))
    }

    static func legacyColorHex(for token: String) -> String? {
        let lower = token.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if lower.contains("merah") { return MascotColorSwatch.merah.hex }
        if lower.contains("biru") { return MascotColorSwatch.biru.hex }
        if lower.contains("hijau") { return MascotColorSwatch.hijau.hex }
        if lower.contains("hitam") { return MascotColorSwatch.hitam.hex }
        if lower.contains("coklat") || lower.contains("cokelat") { return MascotColorSwatch.coklat.hex }
        if lower.contains("putih") { return MascotColorSwatch.putih.hex }
        return MascotColorHex.normalize(token)
    }
}
