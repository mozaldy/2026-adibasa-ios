import SwiftUI
import UIKit

/// Reusable native iOS 26 Liquid Glass & warm surface building blocks for Adibasa v2.
struct AdibasaCard<Content: View>: View {
    var padding: CGFloat = 16
    var cornerRadius: CGFloat = AdibasaTheme.cardRadius
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(AdibasaTheme.surfaceCard)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(AdibasaTheme.outlineTan.opacity(0.32), lineWidth: 1)
            )
    }
}

struct AdibasaPrimaryButtonStyle: ButtonStyle {
    var color: Color = AdibasaTheme.brandGreen
    var fullWidth: Bool = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(AdibasaTheme.subheading(16))
            .foregroundStyle(.white)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .padding(.horizontal, 20)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(color.gradient)
            )
            .shadow(color: color.opacity(configuration.isPressed ? 0.1 : 0.25), radius: 8, y: 4)
            .scaleEffect(configuration.isPressed ? 0.98 : 1.0)
            .animation(.snappy(duration: 0.18), value: configuration.isPressed)
    }
}

struct AdibasaSecondaryButtonStyle: ButtonStyle {
    var fullWidth: Bool = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(AdibasaTheme.subheading(15))
            .foregroundStyle(AdibasaTheme.brandBrown)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .padding(.horizontal, 18)
            .padding(.vertical, 13)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(AdibasaTheme.surfaceCard)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(AdibasaTheme.outlineTan.opacity(0.55), lineWidth: 1)
            )
            .scaleEffect(configuration.isPressed ? 0.98 : 1.0)
            .animation(.snappy(duration: 0.18), value: configuration.isPressed)
    }
}

struct AdibasaTagPill: View {
    let text: String
    var icon: String? = nil
    var tint: Color = AdibasaTheme.brandGreen
    var foreground: Color? = nil

    var body: some View {
        HStack(spacing: 4) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .semibold))
            }
            Text(text)
                .font(AdibasaTheme.label(12))
                .lineLimit(1)
        }
        .foregroundStyle(foreground ?? tint)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(
            Capsule(style: .continuous)
                .fill(tint.opacity(0.14))
        )
    }
}

/// Consistent deterministic warm avatar badge for the 24 Arekan personas.
struct PersonaAvatarBadge: View {
    let name: String
    let accentHex: UInt
    var size: CGFloat = 44

    private var color: Color {
        Color(
            red: Double((accentHex >> 16) & 0xFF) / 255.0,
            green: Double((accentHex >> 8) & 0xFF) / 255.0,
            blue: Double(accentHex & 0xFF) / 255.0
        )
    }

    private var initials: String {
        let parts = name.split(separator: " ")
        if parts.count >= 2 {
            return "\(parts[0].prefix(1))\(parts[1].prefix(1))".uppercased()
        }
        return String(name.prefix(2)).uppercased()
    }

    var body: some View {
        ZStack {
            Circle()
                .fill(color.gradient)
            Text(initials)
                .font(.system(size: size * 0.36, weight: .bold, design: .serif))
                .foregroundStyle(.white)
        }
        .frame(width: size, height: size)
        .overlay(
            Circle()
                .strokeBorder(.white.opacity(0.28), lineWidth: 1.5)
        )
        .shadow(color: color.opacity(0.22), radius: 4, y: 2)
    }
}

struct GlassFloatingPill<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .glassEffect(.regular.interactive(), in: .capsule)
    }
}

enum Haptics {
    static func light() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    static func medium() {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static func error() {
        UINotificationFeedbackGenerator().notificationOccurred(.error)
    }
}
