import SwiftUI

/// Reusable Rive character dialogue stage for Belajar lessons and guided Ngobrol.
/// During learning/exposure (`showContextualCue == true`), displays setting and translation cues.
/// During unaided mastery checks (`showContextualCue == false`), fades revealing cues so the
/// learner relies on memory rather than copied visuals or translations.
struct DialogueSceneCard: View {
    let personaId: String
    let settingLabel: String
    let dialogueLine: String
    let translation: String?
    let showContextualCue: Bool
    let characterState: RiveCharacterState
    var compact: Bool = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("journey.paused") private var paused = false

    private var asset: RiveCharacterAsset {
        RiveCharacterAsset.from(personaId: personaId) ?? .wulan
    }

    private var moving: Bool {
        !reduceMotion && !paused && scenePhase == .active
    }

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            ZStack {
                if showContextualCue {
                    PersonaStageBackdrop(personaId: personaId, showAtmosphere: true, isLandscape: false)
                } else {
                    // Fade revealing scenery during independent mastery checks.
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(AdibasaTheme.surfaceCream)
                }
                RiveRigView(
                    subject: .persona(asset),
                    state: characterState,
                    framing: .videoCall,
                    moving: moving
                )
            }
            .frame(width: compact ? 64 : 84, height: compact ? 64 : 84)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(AdibasaTheme.outlineTan.opacity(0.45), lineWidth: 1)
            }
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(asset.displayName)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(AdibasaTheme.brandGreenDark)
                    if !settingLabel.isEmpty && !compact {
                        Text("· \(settingLabel)")
                            .font(.caption)
                            .foregroundStyle(AdibasaTheme.secondaryInk)
                            .lineLimit(1)
                    }
                }

                Text("“\(dialogueLine)”")
                    .font(compact ? .headline : AdibasaTheme.word)
                    .foregroundStyle(AdibasaTheme.brandBrown)
                    .fixedSize(horizontal: false, vertical: true)

                if showContextualCue, let translation, !translation.isEmpty {
                    Text(translation)
                        .font(.subheadline)
                        .foregroundStyle(AdibasaTheme.secondaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(compact ? 10 : 14)
        .background(AdibasaTheme.surfaceCard, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(AdibasaTheme.outlineTan.opacity(0.4), lineWidth: 1)
        }
        .accessibilityElement(children: .combine)
    }
}
