import Foundation
import RiveRuntime
import SwiftUI

/// Retains a single live `RiveViewModel` for `mascots.riv` (`Mascot` / `ChatStateMachine`)
/// and binds `MascotVM` via `enableAutoBind` for live dynamic wardrobe recoloring.
/// Changing character, outfit style, colors, or emotion never interrupts breathing or 3.5s auto-blink.
final class RiveMascotController {
    let player: RiveViewModel?
    private var viewModelInstance: RiveDataBindingViewModel.Instance?
    private var pendingCharacter: PersonaCharacter = .adi
    private var pendingOutfit: MascotOutfit = .default
    private var pendingState: RiveCharacterState = .idle

    init() {
        guard let url = RiveMascotSpec.bundleURL(),
              let data = try? Data(contentsOf: url),
              let riveFile = try? RiveFile(data: data, loadCdn: false) else {
            self.player = nil
            return
        }

        let model = RiveModel(riveFile: riveFile)
        let vm = RiveViewModel(
            model,
            stateMachineName: RiveMascotSpec.stateMachineName,
            fit: .contain,
            alignment: .center,
            autoPlay: true,
            artboardName: RiveMascotSpec.artboardName
        )
        self.player = vm

        vm.riveModel?.enableAutoBind { [weak self] instance in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.viewModelInstance = instance
                self.applyColors(from: self.pendingOutfit)
            }
        }
    }

    func apply(character: PersonaCharacter, outfit: MascotOutfit, state: RiveCharacterState) {
        pendingCharacter = character
        pendingOutfit = outfit
        pendingState = state

        guard let player else { return }
        player.setInput("isListening", value: state.isListening)
        player.setInput("isThinking", value: state.isThinking)
        player.setInput("isTalking", value: state.isTalking)
        player.setInput("emotion", value: Float(state.emotion.rawValue))
        player.setInput("character", value: Float(character.riveCharacterIndex))
        player.setInput("bajuStyle", value: Float(outfit.bajuStyle.rawValue))
        player.setInput("celanaStyle", value: Float(outfit.celanaStyle.rawValue))
        player.setInput("sepatuStyle", value: Float(outfit.sepatuStyle.rawValue))
        applyColors(from: outfit)
    }

    private func applyColors(from outfit: MascotOutfit) {
        recolor("bajuColor", rgb: outfit.bajuRGB)
        recolor("celanaColor", rgb: outfit.celanaRGB)
        recolor("sepatuColor", rgb: outfit.sepatuRGB)
    }

    private func recolor(_ propertyPath: String, rgb: UInt32) {
        guard let colorProp = viewModelInstance?.colorProperty(fromPath: propertyPath) else {
            return
        }
        colorProp.set(
            red: CGFloat((rgb >> 16) & 0xFF) / 255.0,
            green: CGFloat((rgb >> 8) & 0xFF) / 255.0,
            blue: CGFloat(rgb & 0xFF) / 255.0,
            alpha: 1.0
        )
    }
}

/// Reusable SwiftUI view rendering the unified `mascots.riv` rig with live character, outfit,
/// dynamic Data Binding colors, and emotion/pose state updates.
struct RiveMascotView: View {
    let character: PersonaCharacter
    var outfit: MascotOutfit = .default
    var state: RiveCharacterState = .idle
    var framing: RiveCharacterView.Framing = .fullBody

    @State private var controller = RiveMascotController()

    private struct RenderSnapshot: Equatable {
        let character: PersonaCharacter
        let outfit: MascotOutfit
        let state: RiveCharacterState
    }

    private var snapshot: RenderSnapshot {
        RenderSnapshot(character: character, outfit: outfit, state: state)
    }

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)

            ZStack {
                if let player = controller.player {
                    switch framing {
                    case .fullBody:
                        player.view()
                            .frame(width: geo.size.width, height: geo.size.height)
                    case .bust:
                        player.view()
                            .frame(width: side * 1.6, height: side * 1.6)
                            .offset(y: side * 0.30)
                            .frame(width: geo.size.width, height: geo.size.height)
                            .clipped()
                    case .videoCall:
                        let artboardSide = geo.size.height * 1.50
                        player.view()
                            .frame(width: artboardSide, height: artboardSide)
                            .offset(y: (artboardSide - geo.size.height) * 0.5 - geo.size.height * 0.02)
                            .frame(width: geo.size.width, height: geo.size.height)
                            .clipped()
                    }
                } else {
                    Image(character.assetName)
                        .resizable()
                        .scaledToFit()
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .allowsHitTesting(false)
        .onAppear {
            controller.apply(character: character, outfit: outfit, state: state)
        }
        .onChange(of: snapshot) { _, next in
            controller.apply(character: next.character, outfit: next.outfit, state: next.state)
        }
    }
}
