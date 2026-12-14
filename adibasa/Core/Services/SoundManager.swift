import AVFoundation
import Foundation
import Observation

/// Plays lesson feedback audio (`benar.mp3`, `salah.mp3`) without interrupting background audio.
@Observable
final class SoundManager {
    private var correctPlayer: AVAudioPlayer?
    private var wrongPlayer: AVAudioPlayer?
    var isMuted = UserDefaults.standard.bool(forKey: "lesson.soundMuted") {
        didSet { UserDefaults.standard.set(isMuted, forKey: "lesson.soundMuted") }
    }

    init() {
        configureAudioSession()
        correctPlayer = loadPlayer(named: "benar")
        wrongPlayer = loadPlayer(named: "salah")
    }

    func playCorrect() {
        Haptics.success()
        guard !isMuted else { return }
        correctPlayer?.currentTime = 0
        correctPlayer?.play()
    }

    func playWrong() {
        Haptics.error()
        guard !isMuted else { return }
        wrongPlayer?.currentTime = 0
        wrongPlayer?.play()
    }

    private func configureAudioSession() {
        try? AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default, options: [.mixWithOthers])
    }

    private func loadPlayer(named name: String) -> AVAudioPlayer? {
        let url =
            Bundle.main.url(forResource: name, withExtension: "mp3", subdirectory: "Resources/Audio")
            ?? Bundle.main.url(forResource: name, withExtension: "mp3", subdirectory: "Audio")
            ?? Bundle.main.url(forResource: name, withExtension: "mp3")
        guard let url else { return nil }
        let player = try? AVAudioPlayer(contentsOf: url)
        player?.prepareToPlay()
        return player
    }
}
