import SwiftUI

/// Centralized visual tokens for Adibasa v2.
/// Preserves the warm Javanese batik-inspired palette while adapting natively to iOS 26 Light & Dark Mode.
enum AdibasaTheme {
    // MARK: - Brand Palette (Adaptive Light & Dark from Assets.xcassets/BrandColors)
    static let brandBrown = Color("BrandColors/BrandBrown")
    static let onAction = Color("BrandColors/OnAction")
    static let secondaryInk = Color("BrandColors/SecondaryInk")
    static let brandGreen = Color("BrandColors/BrandGreen")
    static let brandGreenDark = Color("BrandColors/BrandGreenDark")
    static let surfaceCream = Color("BrandColors/SurfaceCream")
    static let surfaceCard = Color("BrandColors/SurfaceCard")
    static let outlineTan = Color("BrandColors/OutlineTan")
    static let gold = Color("BrandColors/Gold")
    static let silver = Color("BrandColors/Silver")
    static let bronze = Color("BrandColors/Bronze")
    static let successBackground = Color("BrandColors/SuccessBackground")
    static let successText = Color("BrandColors/SuccessText")
    static let destructive = Color("BrandColors/Destructive")
    static let destructiveBg = Color("BrandColors/DestructiveBg")
    static let destructiveText = Color("BrandColors/DestructiveText")

    static let confettiColors: [Color] = [
        Color("BrandColors/ConfettiBlue"),
        Color("BrandColors/ConfettiBrown"),
        Color("BrandColors/ConfettiGreen"),
        Color("BrandColors/ConfettiLime"),
        Color("BrandColors/ConfettiOrange"),
        Color("BrandColors/ConfettiTangerine"),
        Color("BrandColors/ConfettiYellow"),
    ]

    // MARK: - Typography (Apple Native New York Serif + SF Pro)
    static let displayTitle = Font.system(.title, design: .serif, weight: .bold)
    static let heading = Font.system(.title2, design: .serif, weight: .bold)
    static let word = Font.system(.headline, design: .serif, weight: .bold)
    static let subheading = Font.system(.headline, design: .rounded)
    static let label = Font.system(.caption, design: .rounded, weight: .semibold)

    // MARK: - Layout Tokens
    static let cardRadius: CGFloat = 22
    static let pillRadius: CGFloat = 16
    static let compactRadius: CGFloat = 14
    static let screenPadding: CGFloat = 16
}
