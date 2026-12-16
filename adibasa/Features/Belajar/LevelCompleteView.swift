import ConfettiSwiftUI
import SwiftUI

struct LevelCompleteView: View {
    @Environment(AppState.self) private var appState

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @AppStorage("journey.paused") private var paused = false

    let lessonTitle: String
    var unit: JourneyUnit? = nil
    let earnedStars: Int
    let starsDelta: Int
    let correctCount: Int
    let totalCount: Int
    let durationSeconds: Int
    let currentStreak: Int
    let learnedWords: [String]
    var newlyMasteredSenseIds: [String] = []
    var onStartFocusedRetry: ((Lesson) -> Void)? = nil
    let onFinish: () -> Void

    @State private var confettiCounter = 0

    private var accuracyPercent: Int {
        guard totalCount > 0 else { return 0 }
        return Int((Double(correctCount) / Double(totalCount) * 100).rounded())
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                RiveMascotView(
                    character: appState.currentUser.personaCharacter,
                    outfit: appState.currentUser.mascotOutfit,
                    state: earnedStars >= 3 ? .celebrating : .happy,
                    framing: .fullBody, moving: !paused
                )
                .frame(width: 170, height: 170)
                .padding(.top, 12)

                VStack(spacing: 6) {
                    Text("Pelajaran Rampung!")
                        .font(AdibasaTheme.displayTitle)
                        .foregroundStyle(AdibasaTheme.brandBrown)
                    Text(lessonTitle)
                        .font(.body.weight(.medium))
                        .foregroundStyle(AdibasaTheme.secondaryInk)
                }

                // Star showcase
                HStack(spacing: 14) {
                    ForEach(1...3, id: \.self) { i in
                        Image(systemName: i <= earnedStars ? "star.fill" : "star")
                            .font(.system(size: 42))
                            .foregroundStyle(i <= earnedStars ? AdibasaTheme.gold : AdibasaTheme.outlineTan)
                            .scaleEffect(i == 2 ? 1.15 : 1.0)
                    }
                }
                .padding(.vertical, 6)

                AdibasaCard(padding: 16) {
                    VStack(spacing: 12) {
                        statRow(icon: "checkmark.seal.fill", label: "Akurasi", value: "\(accuracyPercent)% (\(correctCount)/\(totalCount))")
                        Divider()
                        statRow(icon: "star.fill", label: "Tambahan Bintang", value: starsDelta > 0 ? "+\(starsDelta) bintang baru" : "Skor terbaik tetap terjaga")
                        Divider()
                        statRow(icon: "flame.fill", label: "Hari berturut-turut", value: "\(currentStreak) hari")
                        Divider()
                        statRow(icon: "clock.fill", label: "Durasi", value: "\(durationSeconds) detik")
                    }
                }

                if !newlyMasteredSenseIds.isEmpty {
                    AdibasaCard(padding: 16) {
                        VStack(alignment: .leading, spacing: 10) {
                            Label("Dikuasai di sesi ini", systemImage: "checkmark.seal.fill")
                                .font(AdibasaTheme.subheading)
                                .foregroundStyle(AdibasaTheme.brandGreenDark)
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 128))], alignment: .leading) {
                                ForEach(newlyMasteredSenseIds, id: \.self) { sid in
                                    if let sense = VocabularyCatalog.sense(for: sid) {
                                        AdibasaTagPill(text: sense.form, icon: "checkmark.circle.fill")
                                    }
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }

                if let unit, unit.hasMasteryCatalog {
                    let progress = appState.currentUser.progress
                    let mastered = unit.masteredSenseIds(progress).count
                    let total = unit.requiredSenseIds.count
                    let remaining = unit.remainingSenseIds(progress)
                    AdibasaCard(padding: 16) {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text("Penguasaan \(unit.title)")
                                    .font(AdibasaTheme.subheading)
                                    .foregroundStyle(AdibasaTheme.brandBrown)
                                Spacer()
                                Text("\(mastered) dari \(total)")
                                    .font(.subheadline.bold().monospacedDigit())
                                    .foregroundStyle(AdibasaTheme.brandGreenDark)
                            }
                            ProgressView(value: Double(mastered), total: Double(max(1, total)))
                                .tint(AdibasaTheme.brandGreen)

                            if remaining.isEmpty {
                                Label("Semua target unit ini sudah dikuasai! Unit berikutnya terbuka.", systemImage: "party.popper.fill")
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(AdibasaTheme.successText)
                            } else {
                                let preview = remaining.prefix(3).compactMap { VocabularyCatalog.sense(for: $0)?.form }.joined(separator: ", ")
                                Text("Masih perlu latihan mandiri: \(preview)\(remaining.count > 3 ? " (+\(remaining.count - 3) lagi)" : "")")
                                    .font(.subheadline)
                                    .foregroundStyle(AdibasaTheme.secondaryInk)

                                if let retryLesson = appState.learningCourse.focusedRetryLesson(for: unit, progress: progress),
                                   let onStartFocusedRetry {
                                    Button(retryLesson.title) {
                                        onFinish()
                                        onStartFocusedRetry(retryLesson)
                                    }
                                    .buttonStyle(AdibasaSecondaryButtonStyle())
                                } else if let firstMissing = remaining.first,
                                          VocabularyCatalog.sense(for: firstMissing)?.practiceCard != nil {
                                    Button("Latih di Ngobrol") {
                                        onFinish()
                                        appState.startGuidedPractice(
                                            senseId: firstMissing,
                                            partnerPersonaId: unit.handoffPersonaId ?? unit.guidePersonaId
                                        )
                                    }
                                    .buttonStyle(AdibasaSecondaryButtonStyle())
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }

                if !learnedWords.isEmpty {
                    AdibasaCard(padding: 16) {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Kata baru di Kamus")
                                .font(AdibasaTheme.subheading)
                                .foregroundStyle(AdibasaTheme.brandBrown)
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 128))], alignment: .leading) {
                                ForEach(learnedWords, id: \.self) { word in
                                    AdibasaTagPill(text: word, icon: "book.fill")
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }

                Button("Selesai", action: onFinish)
                    .buttonStyle(AdibasaPrimaryButtonStyle())
                    .padding(.top, 8)
            }
            .padding(20)
            .confettiCannon(
                trigger: $confettiCounter,
                num: 55,
                colors: AdibasaTheme.confettiColors,
                confettiSize: 11,
                rainHeight: 650,
                openingAngle: .degrees(30),
                closingAngle: .degrees(150),
                radius: 380
            )
        }
        .onAppear {
            Haptics.success()
            if !reduceMotion && !paused { confettiCounter += 1 }
        }
    }

    private func statRow(icon: String, label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(label, systemImage: icon)
                .font(.subheadline)
                .foregroundStyle(AdibasaTheme.secondaryInk)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(value)
                .font(AdibasaTheme.subheading)
                .foregroundStyle(AdibasaTheme.brandBrown)
        }
    }
}
