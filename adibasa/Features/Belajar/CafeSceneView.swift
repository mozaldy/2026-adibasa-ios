import SwiftUI

/// Rive and the illustrated layers share an 840 × 414 stage. Keep the
/// character's 512-point artboard square even when the stage is resized.
struct CafeSceneView: View {
    let scene: CafeLesson.Scene
    var compact = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.scenePhase) private var phase
    @AppStorage("journey.paused") private var paused = false
    @State private var replay = 0
    @State private var pose = RiveCharacterState.idle
    @State private var sip = 0.0
    @State private var speaking = false
    @State private var running = false

    private var animated: Bool { !reduceMotion && !paused && phase == .active }
    private var isBima: Bool { scene == .bima }
    private var finishedLevel: Double { scene == .already ? 1 : 0 }
    private var horizontalCompact: Bool { compact && !typeSize.isAccessibilitySize }

    var body: some View {
        let layout = horizontalCompact
            ? AnyLayout(HStackLayout(alignment: .center, spacing: 12))
            : AnyLayout(VStackLayout(alignment: .leading, spacing: compact ? 8 : 10))

        layout {
            stage
            dialogueBar
        }
        .task(id: animated ? replay : nil) {
            guard animated else { return }
            await play()
        }
    }

    private var stage: some View {
        Color.clear
            .aspectRatio(840 / 414, contentMode: .fit)
            .overlay {
                GeometryReader { frame in
                    let scale = frame.size.width / 840
                    ZStack(alignment: .topLeading) {
                        CafeBackdrop()
                        RiveRigView(subject: isBima ? .persona(.bima) : .cafeWulan,
                                    state: animated ? pose : .happy, framing: .fullBody,
                                    moving: animated && running)
                            .frame(width: 512 * 1.06 * scale, height: 512 * 1.06 * scale)
                            .offset(x: 159 * scale, y: -10 * scale)
                        CafeForeground(sipProgress: animated ? sip : finishedLevel, showDrink: !isBima)
                    }
                    .frame(width: frame.size.width, height: frame.size.height, alignment: .topLeading)
                }
            }
            .clipShape(.rect(cornerRadius: compact ? AdibasaTheme.compactRadius : 20))
            .frame(width: horizontalCompact ? 140 : nil, height: horizontalCompact ? 69 : nil)
            .frame(maxWidth: horizontalCompact ? nil : (compact ? 180 : 560))
            .frame(maxWidth: horizontalCompact ? nil : .infinity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(scene.description)
    }

    private var dialogueBar: some View {
        HStack(spacing: horizontalCompact ? 8 : 10) {
            VStack(alignment: .leading, spacing: horizontalCompact ? 2 : 6) {
                dialogue(isBima ? "Bima" : "Kamu", scene.prompt)
                if scene == .already {
                    Text("Sudah minum?")
                        .font(.subheadline)
                        .foregroundStyle(AdibasaTheme.secondaryInk)
                }
                if let reply = scene.reply {
                    dialogue("Wulan", speaking || !animated ? reply : "…")
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Wulan, \(reply)")
                }
            }
            Spacer(minLength: 0)
            if !paused && !reduceMotion {
                Button("Putar ulang adegan", systemImage: "arrow.counterclockwise") {
                    replay += 1
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
                .controlSize(.large)
                .accessibilityIdentifier("cafe.replay")
            }
        }
    }

    @ViewBuilder
    private func dialogue(_ speaker: String, _ line: String) -> some View {
        if horizontalCompact {
            VStack(alignment: .leading, spacing: 2) {
                Text(speaker)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AdibasaTheme.secondaryInk)
                Text(line)
                    .font(.headline)
                    .foregroundStyle(AdibasaTheme.brandBrown)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
        } else {
            Text("\(Text(speaker).font(.subheadline).foregroundStyle(AdibasaTheme.secondaryInk))  \(line)")
                .font(.headline)
                .foregroundStyle(AdibasaTheme.brandBrown)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func play() async {
        running = true
        speaking = false
        pose = .idle
        sip = 0
        do {
            if scene == .already {
                try await Task.sleep(for: .milliseconds(380))
                pose = .init(isSipping: true)
                try await Task.sleep(for: .milliseconds(600))
                withAnimation(.easeInOut(duration: 0.78)) { sip = 1 }
                try await Task.sleep(for: .milliseconds(840))
                pose = .idle
                try await Task.sleep(for: .milliseconds(650))
            } else {
                try await Task.sleep(for: .milliseconds(460))
            }
            speaking = true
            pose = .init(isTalking: true, emotion: .happy)
            try await Task.sleep(for: .milliseconds(isBima ? 1050 : 760))
            pose = .happy
            try await Task.sleep(for: .milliseconds(340))
            running = false
        } catch {
            // The new task owns the next pose after replay, dismissal or interruption.
        }
    }
}
