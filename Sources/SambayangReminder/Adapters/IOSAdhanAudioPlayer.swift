import Foundation
import AVFoundation
import MediaPlayer
import Observation
import SambayangDomain

private final class AtomicPlayingFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var value = false

    func get() -> Bool {
        lock.withLock { value }
    }

    func set(_ newValue: Bool) {
        lock.withLock { value = newValue }
    }
}

@MainActor
@Observable
final class IOSAdhanAudioPlayer: NSObject, AVAudioPlayerDelegate {
    private(set) var isPlaying = false
    private(set) var playingPrayer: PrayerName?
    private(set) var currentTime: TimeInterval = 0
    private(set) var duration: TimeInterval = 170

    @ObservationIgnored
    var onNaturalCompletion: (@MainActor () -> Void)?

    @ObservationIgnored
    private var player: AVAudioPlayer?
    @ObservationIgnored
    private var progressTimer: Timer?
    @ObservationIgnored
    private var remoteCommandsConfigured = false
    @ObservationIgnored
    nonisolated private let atomicPlaying = AtomicPlayingFlag()

    nonisolated var isPlayingSnapshot: Bool {
        atomicPlaying.get()
    }

    private func updatePlayingSnapshot(_ playing: Bool) {
        atomicPlaying.set(playing)
    }

    override init() {
        super.init()
        configureAudioSession()
        configureRemoteCommands()
    }

    func play(prayer: PrayerName) {
        let resourceName = prayer.isFajr ? "fajr_adhan" : "adhan"
        guard let url = Bundle.main.url(forResource: resourceName, withExtension: "mp3") else {
            return
        }

        do {
            configureAudioSession()
            let newPlayer = try AVAudioPlayer(contentsOf: url)
            newPlayer.delegate = self
            newPlayer.prepareToPlay()
            player = newPlayer
            duration = newPlayer.duration > 0 ? newPlayer.duration : (prayer.isFajr ? 190 : 219)
            currentTime = 0
            playingPrayer = prayer
            isPlaying = newPlayer.play()
            updatePlayingSnapshot(isPlaying)
            startProgressTimer()
            updateNowPlayingInfo(prayer: prayer, elapsed: 0, total: duration, rate: isPlaying ? 1.0 : 0.0)
        } catch {
            stop()
        }
    }

    func togglePlayPause() {
        if let player, player.isPlaying {
            player.pause()
            isPlaying = false
            updatePlayingSnapshot(false)
            stopProgressTimer()
            if let playingPrayer {
                updateNowPlayingInfo(prayer: playingPrayer, elapsed: player.currentTime, total: duration, rate: 0.0)
            }
        } else if let player, playingPrayer != nil {
            configureAudioSession()
            if player.currentTime >= max(0, player.duration - 0.5) {
                player.currentTime = 0
            }
            isPlaying = player.play()
            updatePlayingSnapshot(isPlaying)
            startProgressTimer()
            if let playingPrayer {
                updateNowPlayingInfo(prayer: playingPrayer, elapsed: player.currentTime, total: duration, rate: 1.0)
            }
        } else {
            play(prayer: .dhuhr)
        }
    }

    func stop() {
        stopProgressTimer()
        player?.stop()
        player = nil
        isPlaying = false
        updatePlayingSnapshot(false)
        playingPrayer = nil
        currentTime = 0
        duration = 170
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
    }

    private func configureAudioSession() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [])
            try session.setActive(true)
        } catch {
            // Audio session best effort
        }
    }

    private func configureRemoteCommands() {
        guard !remoteCommandsConfigured else { return }
        remoteCommandsConfigured = true
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, !self.isPlaying else { return }
                self.togglePlayPause()
            }
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.isPlaying else { return }
                self.togglePlayPause()
            }
            return .success
        }
        center.stopCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.stop()
            }
            return .success
        }
    }

    private func startProgressTimer() {
        stopProgressTimer()
        progressTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, let player = self.player else { return }
                self.currentTime = player.currentTime
                self.duration = player.duration > 0 ? player.duration : self.duration
                self.isPlaying = player.isPlaying
            }
        }
    }

    private func stopProgressTimer() {
        progressTimer?.invalidate()
        progressTimer = nil
    }

    private func updateNowPlayingInfo(prayer: PrayerName, elapsed: TimeInterval, total: TimeInterval, rate: Float) {
        let title = prayer.isFajr
            ? "Fajr Adhan (Prayer is Better than Sleep)"
            : "\(prayer.rawValue) Adhan Recitation"
        MPNowPlayingInfoCenter.default().nowPlayingInfo = [
            MPMediaItemPropertyTitle: title,
            MPMediaItemPropertyArtist: "Adhan & Prayer Reminder",
            MPMediaItemPropertyPlaybackDuration: total,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: elapsed,
            MPNowPlayingInfoPropertyPlaybackRate: rate,
        ]
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.stopProgressTimer()
            self.isPlaying = false
            self.updatePlayingSnapshot(false)
            self.playingPrayer = nil
            self.currentTime = 0
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            if flag {
                self.onNaturalCompletion?()
            }
        }
    }
}
