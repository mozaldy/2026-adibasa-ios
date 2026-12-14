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

/// Use native controls so iOS owns focus, pressed, and accessibility behavior.
struct AdibasaPrimaryButtonStyle: PrimitiveButtonStyle {
    var floating = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let button = Button(role: configuration.role, action: configuration.trigger) {
            configuration.label
                .font(.headline)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: 24)
                .foregroundStyle(AdibasaTheme.onAction)
        }
        .controlSize(.large)
        .tint(AdibasaTheme.brandGreen)

        if !isEnabled {
            // System dimming on a pale surface makes the action unreadable.
            configuration.label
                .font(.headline)
                .multilineTextAlignment(.center)
                .foregroundStyle(AdibasaTheme.secondaryInk)
                .padding(.horizontal, 16)
                .frame(maxWidth: .infinity, minHeight: 54)
                .background(AdibasaTheme.surfaceCard, in: Capsule())
                .accessibilityAddTraits(.isButton)
        } else if floating {
            button.buttonStyle(.glassProminent)
        } else {
            button.buttonStyle(.borderedProminent)
        }
    }
}

struct AdibasaSecondaryButtonStyle: PrimitiveButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button(role: configuration.role, action: configuration.trigger) {
            configuration.label
                .font(.headline)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: 24)
        }
        .buttonStyle(.bordered)
        .controlSize(.large)
        .tint(configuration.role == .destructive ? AdibasaTheme.destructiveText : AdibasaTheme.brandGreenDark)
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
                    .font(.caption.weight(.semibold))
            }
            Text(text)
                .font(AdibasaTheme.label)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(foreground ?? AdibasaTheme.brandBrown)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(tint.opacity(0.14))
        )
    }
}

/// Consistent deterministic warm avatar badge for the Arekan personas.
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
