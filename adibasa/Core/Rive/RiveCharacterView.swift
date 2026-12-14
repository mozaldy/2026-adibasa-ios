import RiveRuntime
import SwiftUI

/// Reusable SwiftUI host for Adibasa's 7 rigged `.riv` characters (`ChatStateMachine`).
/// Keeps a single `RiveViewModel` instance alive while state inputs change so the
/// built-in 3.5s auto-blink and idle breathing loops never stutter or restart.
struct RiveCharacterView: View {
    enum Framing: Equatable {
        /// Aspect-fit full `512 × 512` standing character (for hero cards, mascot picker, celebrations).
        case fullBody
        /// Tight `320 × 320` bust/portrait crop centered on `(256, 160)` (for circular avatars).
        case bust
        /// Medium close-up / waist-up webcam framing (`512 × 344` top crop) for wide landscape video stages.
        case videoCall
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
                    case .videoCall:
                        // Medium close-up webcam framing: maps artboard y = 0...345 across container height
                        // so eyes/face land on the rule-of-thirds line (~46%) with shoulders/hands cleanly framed.
                        let artboardSide = geo.size.height * 1.50
                        viewModel.view()
                            .frame(width: artboardSide, height: artboardSide)
                            .offset(y: (artboardSide - geo.size.height) * 0.5 - geo.size.height * 0.02)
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
/// Intentionally soft and low-contrast behind the center so the rigged vector character pops cleanly like a video call.
struct PersonaStageBackdrop: View {
    let personaId: String
    var showAtmosphere: Bool = true
    var isLandscape: Bool = false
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
                colors: [glowColor.opacity(isDark ? 0.30 : 0.36), .clear],
                center: .init(x: 0.5, y: 0.42),
                startRadius: 8,
                endRadius: isLandscape ? 160 : 85
            )

            if showAtmosphere {
                if isLandscape {
                    landscapeScene
                } else {
                    atmosphereOverlay
                        .opacity(isDark ? 0.22 : 0.18)
                }
            }

            // Soft vignette on landscape video edges to frame the character cleanly
            if isLandscape {
                LinearGradient(
                    colors: [.clear, .black.opacity(isDark ? 0.30 : 0.08)],
                    startPoint: .center,
                    endPoint: .bottom
                )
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
    private var landscapeScene: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height

            switch personaId {
            case "char_wulan":
                // Sunlit Buduran home terrace with leafy plants framing left & right
                ZStack {
                    // Soft sunlit window frame in background
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(.white.opacity(isDark ? 0.06 : 0.32))
                        .frame(width: w * 0.44, height: h * 0.72)
                        .position(x: w * 0.5, y: h * 0.44)

                    // Terrace horizon ledge
                    Rectangle()
                        .fill(isDark ? SwiftUI.Color(red: 0.18, green: 0.15, blue: 0.11).opacity(0.65) : SwiftUI.Color(red: 0.76, green: 0.67, blue: 0.52).opacity(0.35))
                        .frame(width: w, height: h * 0.24)
                        .position(x: w * 0.5, y: h * 0.88)

                    // Botanical leaves framing left & right edges (out of center face area)
                    Group {
                        Image(systemName: "leaf.fill")
                            .resizable().scaledToFit()
                            .frame(width: h * 0.42)
                            .rotationEffect(.degrees(-24))
                            .position(x: w * 0.09, y: h * 0.34)
                        Image(systemName: "leaf.fill")
                            .resizable().scaledToFit()
                            .frame(width: h * 0.34)
                            .rotationEffect(.degrees(22))
                            .position(x: w * 0.17, y: h * 0.72)
                        Image(systemName: "leaf.fill")
                            .resizable().scaledToFit()
                            .frame(width: h * 0.40)
                            .rotationEffect(.degrees(32))
                            .position(x: w * 0.91, y: h * 0.32)
                        Image(systemName: "leaf.fill")
                            .resizable().scaledToFit()
                            .frame(width: h * 0.30)
                            .rotationEffect(.degrees(-18))
                            .position(x: w * 0.84, y: h * 0.70)
                    }
                    .foregroundStyle(isDark ? SwiftUI.Color(red: 0.48, green: 0.74, blue: 0.44).opacity(0.28) : AdibasaTheme.brandGreenDark.opacity(0.24))
                }

            case "char_bima":
                // Cozy Keputih warkop twilight with warm string lights across the wide frame
                ZStack {
                    // Distant evening skyline / roof silhouette
                    RoundedRectangle(cornerRadius: 8)
                        .fill(SwiftUI.Color.black.opacity(isDark ? 0.28 : 0.08))
                        .frame(width: w * 0.26, height: h * 0.45)
                        .position(x: w * 0.11, y: h * 0.76)
                    RoundedRectangle(cornerRadius: 8)
                        .fill(SwiftUI.Color.black.opacity(isDark ? 0.24 : 0.07))
                        .frame(width: w * 0.24, height: h * 0.52)
                        .position(x: w * 0.90, y: h * 0.74)

                    // Warm wooden warkop counter
                    Rectangle()
                        .fill(isDark ? SwiftUI.Color(red: 0.24, green: 0.17, blue: 0.12).opacity(0.70) : SwiftUI.Color(red: 0.65, green: 0.50, blue: 0.36).opacity(0.28))
                        .frame(width: w, height: h * 0.20)
                        .position(x: w * 0.5, y: h * 0.90)

                    // Festoon string light cord arching across top
                    Path { p in
                        p.move(to: CGPoint(x: 0, y: h * 0.10))
                        p.addQuadCurve(
                            to: CGPoint(x: w, y: h * 0.12),
                            control: CGPoint(x: w * 0.5, y: h * 0.30)
                        )
                    }
                    .stroke(SwiftUI.Color.white.opacity(isDark ? 0.22 : 0.30), lineWidth: 1.2)

                    // Soft warm bokeh bulbs along left & right sides
                    ForEach([0.08, 0.20, 0.33, 0.67, 0.80, 0.92], id: \.self) { t in
                        let arcY = 0.11 + 0.095 * sin(t * .pi)
                        ZStack {
                            Circle()
                                .fill(SwiftUI.Color(red: 1.0, green: 0.82, blue: 0.42).opacity(isDark ? 0.42 : 0.50))
                                .frame(width: 24, height: 24)
                                .blur(radius: 6)
                            Circle()
                                .fill(SwiftUI.Color(red: 1.0, green: 0.92, blue: 0.72).opacity(isDark ? 0.80 : 0.85))
                                .frame(width: 7, height: 7)
                        }
                        .position(x: w * t, y: h * arcY)
                    }
                }

            case "char_hendra_k":
                // Warm Darmo warung penyetan with lantern glow & subtle wooden awning
                ZStack {
                    // Subtle warm bamboo/wood slat lines in background
                    ForEach([0.10, 0.20, 0.80, 0.90], id: \.self) { xFrac in
                        Rectangle()
                            .fill(SwiftUI.Color(red: 0.55, green: 0.34, blue: 0.18).opacity(isDark ? 0.22 : 0.12))
                            .frame(width: 6, height: h)
                            .position(x: w * xFrac, y: h * 0.5)
                    }

                    // Warm glowing hanging lanterns left & right
                    ForEach([0.14, 0.86], id: \.self) { xFrac in
                        ZStack {
                            Circle()
                                .fill(SwiftUI.Color(red: 1.0, green: 0.72, blue: 0.28).opacity(isDark ? 0.35 : 0.40))
                                .frame(width: 56, height: 56)
                                .blur(radius: 14)
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(SwiftUI.Color(red: 0.98, green: 0.76, blue: 0.38).opacity(isDark ? 0.65 : 0.55))
                                .frame(width: 18, height: 24)
                        }
                        .position(x: w * xFrac, y: h * 0.28)
                    }

                    // Subtle batik diamond motif accents near bottom corners
                    ForEach([0.10, 0.90], id: \.self) { xFrac in
                        RoundedRectangle(cornerRadius: 4)
                            .stroke(SwiftUI.Color(red: 0.96, green: 0.72, blue: 0.34).opacity(isDark ? 0.25 : 0.28), lineWidth: 1.5)
                            .frame(width: 24, height: 24)
                            .rotationEffect(.degrees(45))
                            .position(x: w * xFrac, y: h * 0.74)
                    }

                    // Warung counter ledge
                    Rectangle()
                        .fill(isDark ? SwiftUI.Color(red: 0.25, green: 0.15, blue: 0.10).opacity(0.70) : SwiftUI.Color(red: 0.72, green: 0.52, blue: 0.34).opacity(0.28))
                        .frame(width: w, height: h * 0.20)
                        .position(x: w * 0.5, y: h * 0.90)
                }

            case "char_sinta":
                // Sunlit Merr aesthetic café with arched windows & soft diagonal sunbeams
                ZStack {
                    // Arched café windows left & right
                    ForEach([0.14, 0.86], id: \.self) { xFrac in
                        UnevenRoundedRectangle(
                            topLeadingRadius: 44,
                            bottomLeadingRadius: 6,
                            bottomTrailingRadius: 6,
                            topTrailingRadius: 44
                        )
                        .fill(.white.opacity(isDark ? 0.08 : 0.36))
                        .frame(width: w * 0.22, height: h * 0.68)
                        .position(x: w * xFrac, y: h * 0.46)
                    }

                    // Soft diagonal window sunbeams
                    Rectangle()
                        .fill(LinearGradient(colors: [.white.opacity(isDark ? 0.14 : 0.42), .clear], startPoint: .top, endPoint: .bottom))
                        .frame(width: w * 0.18, height: h * 1.5)
                        .rotationEffect(.degrees(24))
                        .position(x: w * 0.24, y: h * 0.44)
                    Rectangle()
                        .fill(LinearGradient(colors: [.white.opacity(isDark ? 0.10 : 0.32), .clear], startPoint: .top, endPoint: .bottom))
                        .frame(width: w * 0.12, height: h * 1.5)
                        .rotationEffect(.degrees(24))
                        .position(x: w * 0.82, y: h * 0.48)

                    // Café tabletop
                    Rectangle()
                        .fill(isDark ? SwiftUI.Color(red: 0.25, green: 0.18, blue: 0.16).opacity(0.65) : SwiftUI.Color(red: 0.82, green: 0.68, blue: 0.58).opacity(0.32))
                        .frame(width: w, height: h * 0.18)
                        .position(x: w * 0.5, y: h * 0.91)
                }

            default:
                EmptyView()
            }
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
