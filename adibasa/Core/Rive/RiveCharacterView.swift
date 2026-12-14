import RiveRuntime
import SwiftUI

/// Reusable SwiftUI host for Adibasa's 7 rigged `.riv` characters (`ChatStateMachine`).
/// Keeps a single `RiveViewModel` instance alive while state inputs change so the
/// built-in 3.5s auto-blink and idle breathing loops never stutter or restart.
struct RiveCharacterView: View {
    enum Framing: Equatable {
        /// Aspect-fit full `512 × 512` standing character (for hero cards, mascot picker, celebrations).
        case fullBody
        /// Tight `320 × 320` bust/portrait crop centered on `(256, 160)` (for chat headers & avatars).
        case bust
    }

    let character: RiveCharacterAsset
    var state: RiveCharacterState = .idle
    var framing: Framing = .fullBody

    var body: some View {
        RiveCharacterCanvas(character: character, state: state, framing: framing)
            .id(character.id)
    }
}

private struct RiveCharacterCanvas: View {
    let character: RiveCharacterAsset
    let state: RiveCharacterState
    let framing: RiveCharacterView.Framing

    @State private var viewModel: RiveViewModel?
    @State private var didLoad = false

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)

            ZStack {
                if let viewModel {
                    switch framing {
                    case .fullBody:
                        viewModel.view()
                            .frame(width: geo.size.width, height: geo.size.height)
                    case .bust:
                        // Exact 320x320 crop centered around (256, 160) on the 512x512 artboard:
                        // scale = 512 / 320 = 1.6, vertical offset = (256 - 160) / 512 * 1.6 = 0.30
                        viewModel.view()
                            .frame(width: side * 1.6, height: side * 1.6)
                            .offset(y: side * 0.30)
                            .frame(width: geo.size.width, height: geo.size.height)
                            .clipped()
                    }
                } else {
                    SwiftUI.Color.clear
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .allowsHitTesting(false)
        .onAppear {
            loadIfNeeded()
            apply(state: state)
        }
        .onChange(of: state) { _, newState in
            apply(state: newState)
        }
    }

    private func loadIfNeeded() {
        guard !didLoad else { return }
        didLoad = true
        guard let url = character.bundleURL(),
              let data = try? Data(contentsOf: url),
              let riveFile = try? RiveFile(data: data, loadCdn: false) else {
            return
        }
        let model = RiveModel(riveFile: riveFile)
        let vm = RiveViewModel(
            model,
            stateMachineName: character.stateMachineName,
            fit: .contain,
            alignment: .center,
            autoPlay: true,
            artboardName: character.artboardName
        )
        self.viewModel = vm
        apply(state: state, to: vm)
    }

    private func apply(state: RiveCharacterState) {
        guard let viewModel else { return }
        apply(state: state, to: viewModel)
    }

    private func apply(state: RiveCharacterState, to vm: RiveViewModel) {
        vm.setInput("isListening", value: state.isListening)
        vm.setInput("isThinking", value: state.isThinking)
        vm.setInput("isTalking", value: state.isTalking)
        vm.setInput("emotion", value: state.emotion.rawValue)
    }
}

/// Subtle, adaptive Light & Dark Mode atmospheric backdrop tailored to each Surabaya/Sidoarjo character's world.
/// Intentionally low-contrast so the rigged vector character and facial expressions always pop cleanly.
struct PersonaStageBackdrop: View {
    let personaId: String
    var showAtmosphere: Bool = true
    @Environment(\.colorScheme) private var colorScheme

    private var isDark: Bool { colorScheme == .dark }

    var body: some View {
        ZStack {
            LinearGradient(
                colors: gradientColors,
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            RadialGradient(
                colors: [glowColor.opacity(isDark ? 0.28 : 0.34), .clear],
                center: .init(x: 0.5, y: 0.36),
                startRadius: 4,
                endRadius: 85
            )

            if showAtmosphere {
                atmosphereOverlay
                    .opacity(isDark ? 0.22 : 0.18)
            }
        }
    }

    private var gradientColors: [SwiftUI.Color] {
        switch personaId {
        case "char_wulan":
            // Buduran morning garden — soft sage & warm parchment
            return isDark
                ? [SwiftUI.Color(red: 0.15, green: 0.23, blue: 0.17), SwiftUI.Color(red: 0.12, green: 0.16, blue: 0.12)]
                : [SwiftUI.Color(red: 0.87, green: 0.93, blue: 0.84), SwiftUI.Color(red: 0.96, green: 0.94, blue: 0.86)]
        case "char_bima":
            // Keputih twilight warkop — cozy indigo & warm amber dusk
            return isDark
                ? [SwiftUI.Color(red: 0.13, green: 0.18, blue: 0.26), SwiftUI.Color(red: 0.19, green: 0.15, blue: 0.12)]
                : [SwiftUI.Color(red: 0.82, green: 0.89, blue: 0.95), SwiftUI.Color(red: 0.96, green: 0.90, blue: 0.81)]
        case "char_hendra_k":
            // Darmo evening warung penyetan — warm terracotta & sogan amber
            return isDark
                ? [SwiftUI.Color(red: 0.27, green: 0.16, blue: 0.11), SwiftUI.Color(red: 0.16, green: 0.12, blue: 0.09)]
                : [SwiftUI.Color(red: 0.97, green: 0.86, blue: 0.74), SwiftUI.Color(red: 0.95, green: 0.91, blue: 0.82)]
        case "char_sinta":
            // Merr sunlit café — soft peach & warm latte
            return isDark
                ? [SwiftUI.Color(red: 0.26, green: 0.17, blue: 0.18), SwiftUI.Color(red: 0.17, green: 0.13, blue: 0.12)]
                : [SwiftUI.Color(red: 0.98, green: 0.88, blue: 0.83), SwiftUI.Color(red: 0.96, green: 0.93, blue: 0.86)]
        default:
            return isDark
                ? [SwiftUI.Color(red: 0.20, green: 0.17, blue: 0.13), SwiftUI.Color(red: 0.14, green: 0.12, blue: 0.10)]
                : [SwiftUI.Color(red: 0.95, green: 0.90, blue: 0.80), SwiftUI.Color(red: 0.98, green: 0.96, blue: 0.91)]
        }
    }

    private var glowColor: SwiftUI.Color {
        switch personaId {
        case "char_wulan": return SwiftUI.Color(red: 0.62, green: 0.82, blue: 0.52)
        case "char_bima": return SwiftUI.Color(red: 0.96, green: 0.78, blue: 0.44)
        case "char_hendra_k": return SwiftUI.Color(red: 0.96, green: 0.68, blue: 0.34)
        case "char_sinta": return SwiftUI.Color(red: 0.98, green: 0.76, blue: 0.64)
        default: return AdibasaTheme.gold
        }
    }

    @ViewBuilder
    private var atmosphereOverlay: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height

            switch personaId {
            case "char_wulan":
                // Soft botanical leaves framing the edges
                ZStack {
                    Image(systemName: "leaf.fill")
                        .resizable()
                        .scaledToFit()
                        .frame(width: w * 0.34)
                        .rotationEffect(.degrees(-28))
                        .position(x: w * 0.14, y: h * 0.26)
                    Image(systemName: "leaf.fill")
                        .resizable()
                        .scaledToFit()
                        .frame(width: w * 0.28)
                        .rotationEffect(.degrees(38))
                        .position(x: w * 0.88, y: h * 0.32)
                    Circle()
                        .fill(.white.opacity(0.6))
                        .frame(width: w * 0.22)
                        .blur(radius: 8)
                        .position(x: w * 0.78, y: h * 0.18)
                }
                .foregroundStyle(isDark ? SwiftUI.Color(red: 0.62, green: 0.86, blue: 0.54) : AdibasaTheme.brandGreenDark)

            case "char_bima":
                // Cozy warkop twilight bokeh string lights
                ZStack {
                    Path { p in
                        p.move(to: CGPoint(x: 0, y: h * 0.18))
                        p.addQuadCurve(
                            to: CGPoint(x: w, y: h * 0.22),
                            control: CGPoint(x: w * 0.5, y: h * 0.30)
                        )
                    }
                    .stroke(SwiftUI.Color.white.opacity(0.45), lineWidth: 1)

                    ForEach([0.18, 0.42, 0.66, 0.86], id: \.self) { t in
                        Circle()
                            .fill(SwiftUI.Color(red: 1.0, green: 0.84, blue: 0.45))
                            .frame(width: w * 0.085)
                            .blur(radius: 1.5)
                            .position(x: w * t, y: h * (0.21 + 0.04 * sin(t * .pi)))
                    }
                }

            case "char_hendra_k":
                // Warm warung lantern glow + subtle batik kawung diamonds
                ZStack {
                    ForEach(0..<4, id: \.self) { idx in
                        RoundedRectangle(cornerRadius: 3)
                            .stroke(SwiftUI.Color(red: 0.98, green: 0.74, blue: 0.36), lineWidth: 1.2)
                            .frame(width: w * 0.16, height: w * 0.16)
                            .rotationEffect(.degrees(45))
                            .position(
                                x: idx.isMultiple(of: 2) ? w * 0.15 : w * 0.86,
                                y: idx < 2 ? h * 0.25 : h * 0.72
                            )
                    }
                    Circle()
                        .fill(SwiftUI.Color(red: 1.0, green: 0.76, blue: 0.36))
                        .frame(width: w * 0.28)
                        .blur(radius: 10)
                        .position(x: w * 0.5, y: h * 0.16)
                }

            case "char_sinta":
                // Sunlit café diagonal window light & soft warm bokeh
                ZStack {
                    Rectangle()
                        .fill(
                            LinearGradient(
                                colors: [.white.opacity(0.75), .clear],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(width: w * 0.28, height: h * 1.4)
                        .rotationEffect(.degrees(24))
                        .position(x: w * 0.26, y: h * 0.42)
                    Rectangle()
                        .fill(
                            LinearGradient(
                                colors: [.white.opacity(0.55), .clear],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(width: w * 0.16, height: h * 1.4)
                        .rotationEffect(.degrees(24))
                        .position(x: w * 0.78, y: h * 0.46)
                }

            default:
                EmptyView()
            }
        }
    }
}

/// Circular bust avatar backed by the character's live rigged `.riv` asset (with tailored backdrop & ring),
/// falling back gracefully to `PersonaAvatarBadge` if no `.riv` asset is mapped.
struct RivePersonaAvatar: View {
    let persona: ArekanPersona
    var state: RiveCharacterState = .idle
    var size: CGFloat = 44

    private var accentColor: SwiftUI.Color {
        SwiftUI.Color(
            red: Double((persona.accentHex >> 16) & 0xFF) / 255.0,
            green: Double((persona.accentHex >> 8) & 0xFF) / 255.0,
            blue: Double(persona.accentHex & 0xFF) / 255.0
        )
    }

    var body: some View {
        if let asset = RiveCharacterAsset.from(persona: persona) {
            ZStack {
                PersonaStageBackdrop(personaId: persona.id, showAtmosphere: size >= 52)
                RiveCharacterView(character: asset, state: state, framing: .bust)
            }
            .clipShape(Circle())
            .frame(width: size, height: size)
            .overlay(
                Circle()
                    .strokeBorder(accentColor.opacity(0.45), lineWidth: 1.5)
            )
        } else {
            PersonaAvatarBadge(name: persona.name, accentHex: persona.accentHex, size: size)
        }
    }
}
