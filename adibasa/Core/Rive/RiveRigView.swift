import RiveRuntime
import SwiftUI

enum RiveSubject: Equatable {
    case persona(RiveCharacterAsset)
    case cafeWulan
    case mascot(PersonaCharacter, MascotOutfit)
}

/// One player per mounted character. Changes to clothing, emotion and pose share its clock.
final class RiveRigController {
    let player: RiveViewModel
    private var wardrobe: RiveDataBindingViewModel.Instance?

    init?(subject: RiveSubject) {
        let url: URL?
        let artboard: String
        let machine: String
        switch subject {
        case .persona(let asset):
            url = asset.bundleURL()
            artboard = asset.artboardName
            machine = asset.stateMachineName
        case .cafeWulan:
            url = RiveCharacterAsset.rigURL("wulan_cafe")
            artboard = RiveCharacterAsset.wulan.artboardName
            machine = RiveCharacterAsset.wulan.stateMachineName
        case .mascot:
            url = RiveMascotSpec.bundleURL()
            artboard = RiveMascotSpec.artboardName
            machine = RiveMascotSpec.stateMachineName
        }
        guard let url, let data = try? Data(contentsOf: url),
              let file = try? RiveFile(data: data, loadCdn: false) else { return nil }
        let model = RiveModel(riveFile: file)
        player = RiveViewModel(model, stateMachineName: machine, fit: .contain, alignment: .center,
                               autoPlay: false, artboardName: artboard)
        if case .mascot = subject {
            model.enableAutoBind { [weak self] instance in self?.wardrobe = instance }
        }
    }

    func apply(subject: RiveSubject, state: RiveCharacterState, moving: Bool) {
        // setInput starts the display link even for paused characters. Write directly instead.
        guard let machine = player.riveModel?.stateMachine else { return }
        machine.getBool("isListening").setValue(state.isListening)
        machine.getBool("isThinking").setValue(state.isThinking)
        machine.getBool("isTalking").setValue(state.isTalking)
        machine.getNumber("emotion").setValue(Float(state.emotion.rawValue))
        if subject == .cafeWulan {
            machine.getBool("isSipping").setValue(state.isSipping)
        } else {
            machine.getNumber("journeyPose").setValue(Float(state.journeyPose.rawValue))
        }
        if case let .mascot(character, outfit) = subject {
            machine.getNumber("character").setValue(Float(character.riveCharacterIndex))
            machine.getNumber("bajuStyle").setValue(Float(outfit.bajuStyle.rawValue))
            machine.getNumber("celanaStyle").setValue(Float(outfit.celanaStyle.rawValue))
            machine.getNumber("sepatuStyle").setValue(Float(outfit.sepatuStyle.rawValue))
            recolor("bajuColor", rgb: outfit.bajuRGB)
            recolor("celanaColor", rgb: outfit.celanaRGB)
            recolor("sepatuColor", rgb: outfit.sepatuRGB)
        }
        setMoving(moving)
        if !moving {
            // Resolve the 120–180 ms pose and expression blends in one static render.
            player.riveView?.advance(delta: 0)
            player.riveView?.advance(delta: subject == .cafeWulan ? 0.6 : 0.2)
        }
    }

    func setMoving(_ moving: Bool) {
        if moving && !player.isPlaying { player.play() }
        if !moving && player.isPlaying { player.pause() }
    }

    private func recolor(_ property: String, rgb: UInt32) {
        wardrobe?.colorProperty(fromPath: property)?.set(
            red: CGFloat((rgb >> 16) & 0xFF) / 255,
            green: CGFloat((rgb >> 8) & 0xFF) / 255,
            blue: CGFloat(rgb & 0xFF) / 255,
            alpha: 1
        )
    }
}

struct RiveRigView: View {
    let subject: RiveSubject
    let state: RiveCharacterState
    let framing: RiveCharacterView.Framing
    let moving: Bool
    var mapCharacter = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var controller: RiveRigController?

    private var playing: Bool { moving && !reduceMotion && scenePhase == .active }

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            ZStack {
                if let controller {
                    let view = controller.player.view()
                    Group {
                        switch framing {
                        case .fullBody:
                            view
                        case .bust:
                            view.frame(width: side * 1.6, height: side * 1.6)
                                .offset(y: side * 0.30)
                        case .videoCall:
                            let size = geo.size.height * 1.50
                            view.frame(width: size, height: size)
                                .offset(y: (size - geo.size.height) * 0.5 - geo.size.height * 0.02)
                        }
                    }
                    .frame(width: geo.size.width, height: geo.size.height)
                    .clipped()
                    .onAppear {
                        if mapCharacter {
                            controller.player.setPreferredFrameRateRange(
                                preferredFrameRateRange: .init(minimum: 15, maximum: 30, preferred: 30))
                        }
                        controller.apply(subject: subject, state: state, moving: playing)
                    }
                    .onChange(of: subject) { controller.apply(subject: subject, state: state, moving: playing) }
                    .onChange(of: state) { controller.apply(subject: subject, state: state, moving: playing) }
                    .onChange(of: playing) { controller.setMoving(playing) }
                    .onDisappear { controller.setMoving(false) }
                } else if case .mascot(let character, _) = subject {
                    Image(character.assetName).resizable().scaledToFit()
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .allowsHitTesting(false)
        .onAppear {
            if controller == nil { controller = RiveRigController(subject: subject) }
        }
    }
}
