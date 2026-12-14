import SwiftUI

/// Reusable SwiftUI view rendering the unified `mascots.riv` rig with live character, outfit,
/// dynamic Data Binding colors, and emotion/pose state updates.
struct RiveMascotView: View {
    let character: PersonaCharacter
    var outfit: MascotOutfit = .default
    var state: RiveCharacterState = .idle
    var framing: RiveCharacterView.Framing = .fullBody

    var moving = true

    var body: some View {
        RiveRigView(subject: .mascot(character, outfit), state: state, framing: framing, moving: moving)
    }
}
