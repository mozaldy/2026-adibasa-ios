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

/// Circular bust avatar backed by the character's live rigged `.riv` asset (with warm gradient ring),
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
                Circle()
                    .fill(accentColor.opacity(0.18))
                RiveCharacterView(character: asset, state: state, framing: .bust)
                    .clipShape(Circle())
            }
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
