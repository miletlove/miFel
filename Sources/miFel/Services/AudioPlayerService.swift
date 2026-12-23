import AVFoundation
import Foundation
import Observation

@Observable
@MainActor
final class AudioPlayerService: NSObject, AVAudioPlayerDelegate {
    var playingEntryID: UUID?
    var isPlaying: Bool = false
    var currentTime: TimeInterval = 0
    var duration: TimeInterval = 0

    private var player: AVAudioPlayer?
    private var progressTimer: Timer?

    func togglePlay(entryID: UUID, url: URL) {
        if playingEntryID == entryID, let player {
            if player.isPlaying {
                player.pause()
                isPlaying = false
                progressTimer?.invalidate()
                progressTimer = nil
            } else {
                player.play()
                isPlaying = true
                startProgressTimer()
            }
            return
        }

        stop()
        guard FileManager.default.fileExists(atPath: url.path) else { return }

        do {
            let newPlayer = try AVAudioPlayer(contentsOf: url)
            newPlayer.delegate = self
            newPlayer.prepareToPlay()
            guard newPlayer.play() else { return }
            player = newPlayer
            playingEntryID = entryID
            duration = newPlayer.duration
            currentTime = 0
            isPlaying = true
            startProgressTimer()
        } catch {
            stop()
        }
    }

    func seek(to time: TimeInterval) {
        guard let player else { return }
        let clamped = max(0, min(time, player.duration))
        player.currentTime = clamped
        currentTime = clamped
    }

    func stop() {
        progressTimer?.invalidate()
        progressTimer = nil
        player?.delegate = nil
        player?.stop()
        player = nil
        playingEntryID = nil
        isPlaying = false
        currentTime = 0
        duration = 0
    }

    private func startProgressTimer() {
        progressTimer?.invalidate()
        progressTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, let player = self.player else { return }
                self.currentTime = player.currentTime
                self.duration = player.duration
            }
        }
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor [weak self] in
            guard let self, self.player === player else { return }
            self.stop()
        }
    }

    nonisolated func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
        Task { @MainActor [weak self] in
            guard let self, self.player === player else { return }
            self.stop()
        }
    }
}
