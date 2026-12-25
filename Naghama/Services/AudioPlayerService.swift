import AVFoundation
import CoreMedia
import Foundation
import MediaPlayer
import UIKit

enum RepeatMode: String, CaseIterable {
    case off
    case all
    case one

    var iconName: String {
        switch self {
        case .off, .all:
            return "repeat"
        case .one:
            return "repeat.1"
        }
    }
}

@MainActor
final class AudioPlayerService: ObservableObject {
    @Published private(set) var currentTrack: Track?
    @Published private(set) var queue: [Track] = []
    @Published private(set) var currentIndex: Int = 0
    @Published private(set) var isPlaying: Bool = false
    @Published private(set) var isBuffering: Bool = false
    @Published private(set) var currentTime: TimeInterval = 0
    @Published private(set) var duration: TimeInterval = 0
    @Published var isShuffleEnabled: Bool = false
    @Published var repeatMode: RepeatMode = .off
    @Published var errorMessage: String?
    @Published var isPlayerPresented: Bool = false

    var onTrackStarted: ((Track) -> Void)?
    var audiusAPIKeyProvider: (() -> String)?

    private var player: AVPlayer?
    private var timeObserverToken: Any?
    private var endObserver: NSObjectProtocol?
    private var failObserver: NSObjectProtocol?
    private var interruptionObserver: NSObjectProtocol?
    private var statusObservation: NSKeyValueObservation?
    private var originalQueue: [Track] = []
    private var isScrubbing: Bool = false
    private var artworkImageCache: [String: UIImage] = [:]

    init() {
        configureAudioSession()
        configureRemoteCommands()
        observeInterruptions()
    }

    deinit {
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
        if let failObserver { NotificationCenter.default.removeObserver(failObserver) }
        if let interruptionObserver { NotificationCenter.default.removeObserver(interruptionObserver) }
        statusObservation?.invalidate()
    }

    var progress: Double {
        guard duration > 0 else { return 0 }
        return min(max(currentTime / duration, 0), 1)
    }

    func play(_ track: Track, in contextQueue: [Track]? = nil) {
        errorMessage = nil

        if let contextQueue, !contextQueue.isEmpty {
            originalQueue = contextQueue
            if isShuffleEnabled {
                var shuffled = contextQueue.filter { $0.id != track.id }.shuffled()
                shuffled.insert(track, at: 0)
                queue = shuffled
                currentIndex = 0
            } else {
                queue = contextQueue
                currentIndex = queue.firstIndex(where: { $0.id == track.id }) ?? 0
            }
        } else if let idx = queue.firstIndex(where: { $0.id == track.id }) {
            currentIndex = idx
        } else {
            queue = [track]
            originalQueue = [track]
            currentIndex = 0
        }

        startCurrentTrack(track)
    }

    func playNextInQueue(_ track: Track) {
        guard currentTrack != nil else {
            play(track)
            return
        }
        queue.removeAll { $0.id == track.id && $0.id != currentTrack?.id }
        let insertIndex = min(currentIndex + 1, queue.count)
        queue.insert(track, at: insertIndex)
    }

    func appendToQueue(_ track: Track) {
        guard currentTrack != nil else {
            play(track)
            return
        }
        if !queue.contains(where: { $0.id == track.id }) {
            queue.append(track)
        }
    }

    func removeFromQueue(at index: Int) {
        guard queue.indices.contains(index) else { return }
        if index == currentIndex { return }
        queue.remove(at: index)
        if index < currentIndex {
            currentIndex -= 1
        }
    }

    func jumpToQueueIndex(_ index: Int) {
        guard queue.indices.contains(index) else { return }
        currentIndex = index
        startCurrentTrack(queue[index])
    }

    func togglePlayPause() {
        guard let player else {
            if let track = currentTrack {
                startCurrentTrack(track)
            }
            return
        }
        if isPlaying {
            player.pause()
            isPlaying = false
        } else {
            if duration > 0 && currentTime >= duration - 0.5 {
                seek(to: 0)
            }
            try? AVAudioSession.sharedInstance().setActive(true)
            player.play()
            isPlaying = true
        }
        updateNowPlayingInfo()
    }

    func skipNext() {
        guard !queue.isEmpty else { return }
        if currentIndex + 1 < queue.count {
            currentIndex += 1
            startCurrentTrack(queue[currentIndex])
        } else if repeatMode == .all {
            currentIndex = 0
            startCurrentTrack(queue[currentIndex])
        } else {
            seek(to: 0)
            player?.pause()
            isPlaying = false
            updateNowPlayingInfo()
        }
    }

    func skipPrevious() {
        guard !queue.isEmpty else { return }
        if currentTime > 3 {
            seek(to: 0)
            return
        }
        if currentIndex > 0 {
            currentIndex -= 1
            startCurrentTrack(queue[currentIndex])
        } else if repeatMode == .all {
            currentIndex = queue.count - 1
            startCurrentTrack(queue[currentIndex])
        } else {
            seek(to: 0)
        }
    }

    func toggleShuffle() {
        isShuffleEnabled.toggle()
        guard let current = currentTrack else { return }
        if isShuffleEnabled {
            var shuffled = queue.filter { $0.id != current.id }.shuffled()
            shuffled.insert(current, at: 0)
            queue = shuffled
            currentIndex = 0
        } else if !originalQueue.isEmpty {
            queue = originalQueue
            currentIndex = queue.firstIndex(where: { $0.id == current.id }) ?? 0
        }
    }

    func cycleRepeatMode() {
        switch repeatMode {
        case .off: repeatMode = .all
        case .all: repeatMode = .one
        case .one: repeatMode = .off
        }
    }

    func beginScrubbing() {
        isScrubbing = true
    }

    func updateScrubbingTime(_ time: TimeInterval) {
        currentTime = max(0, min(time, duration))
    }

    func endScrubbing(at time: TimeInterval) {
        isScrubbing = false
        seek(to: time)
    }

    func seek(to time: TimeInterval) {
        let clamped = max(0, duration > 0 ? min(time, duration) : time)
        let target = CMTime(seconds: clamped, preferredTimescale: 600)
        player?.seek(to: target, toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] _ in
            Task { @MainActor in
                self?.currentTime = clamped
                self?.updateNowPlayingInfo()
            }
        }
    }

    private func startCurrentTrack(_ track: Track) {
        guard let resolvedURL = resolvePlaybackURL(for: track) else {
            errorMessage = "تعذّر الوصول إلى ملف الصوت."
            isPlaying = false
            isBuffering = false
            return
        }

        if track.isLocal && !FileManager.default.fileExists(atPath: resolvedURL.path) {
            errorMessage = "الملف المحلي غير موجود على الجهاز."
            isPlaying = false
            isBuffering = false
            return
        }

        cleanUpObservers()
        currentTrack = track
        currentTime = 0
        duration = track.duration
        isBuffering = !track.isLocal
        errorMessage = nil

        try? AVAudioSession.sharedInstance().setActive(true)

        let item = AVPlayerItem(url: resolvedURL)
        if let player {
            player.replaceCurrentItem(with: item)
        } else {
            player = AVPlayer(playerItem: item)
        }

        player?.automaticallyWaitsToMinimizeStalling = true

        statusObservation = item.observe(\.status, options: [.new]) { [weak self] observedItem, _ in
            Task { @MainActor in
                guard let self else { return }
                switch observedItem.status {
                case .readyToPlay:
                    self.isBuffering = false
                    let itemDuration = CMTimeGetSeconds(observedItem.duration)
                    if itemDuration.isFinite && itemDuration > 0 {
                        self.duration = itemDuration
                    }
                    self.updateNowPlayingInfo()
                case .failed:
                    self.isBuffering = false
                    self.isPlaying = false
                    self.errorMessage = "تعذّر تشغيل هذا المقطع. تحقق من الاتصال أو الملف."
                case .unknown:
                    break
                @unknown default:
                    break
                }
            }
        }

        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.handleTrackEnded()
            }
        }

        failObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemFailedToPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.isBuffering = false
                self?.isPlaying = false
                self?.errorMessage = "انقطع التشغيل أثناء التحميل."
            }
        }

        let interval = CMTime(seconds: 0.25, preferredTimescale: 600)
        timeObserverToken = player?.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            Task { @MainActor in
                guard let self, !self.isScrubbing else { return }
                let seconds = CMTimeGetSeconds(time)
                if seconds.isFinite && seconds >= 0 {
                    self.currentTime = seconds
                }
                if let currentItem = self.player?.currentItem {
                    let itemDuration = CMTimeGetSeconds(currentItem.duration)
                    if itemDuration.isFinite && itemDuration > 0 && abs(itemDuration - self.duration) > 0.5 {
                        self.duration = itemDuration
                    }
                    self.isBuffering = currentItem.isPlaybackLikelyToKeepUp == false && self.isPlaying && !track.isLocal
                }
            }
        }

        player?.play()
        isPlaying = true
        onTrackStarted?(track)
        updateNowPlayingInfo()
        loadArtworkForLockScreen(track)
    }

    private func resolvePlaybackURL(for track: Track) -> URL? {
        if track.source == .audius, let remoteID = track.remoteID {
            let key = audiusAPIKeyProvider?() ?? ""
            return AudiusService.shared.streamURL(for: remoteID, apiKey: key) ?? track.playbackURL
        }
        return track.playbackURL
    }

    private func handleTrackEnded() {
        if repeatMode == .one {
            seek(to: 0)
            player?.play()
            isPlaying = true
            updateNowPlayingInfo()
            return
        }
        skipNext()
    }

    private func cleanUpObservers() {
        if let token = timeObserverToken, let player {
            player.removeTimeObserver(token)
            timeObserverToken = nil
        }
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
            self.endObserver = nil
        }
        if let failObserver {
            NotificationCenter.default.removeObserver(failObserver)
            self.failObserver = nil
        }
        statusObservation?.invalidate()
        statusObservation = nil
    }

    private func configureAudioSession() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [])
            try session.setActive(true)
        } catch {
            print("Naghama audio session error: \(error.localizedDescription)")
        }
    }

    private func observeInterruptions() {
        interruptionObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let info = notification.userInfo,
                  let typeValue = info[AVAudioSessionInterruptionTypeKey] as? UInt,
                  let type = AVAudioSession.InterruptionType(rawValue: typeValue) else {
                return
            }
            Task { @MainActor in
                guard let self else { return }
                switch type {
                case .began:
                    self.player?.pause()
                    self.isPlaying = false
                    self.updateNowPlayingInfo()
                case .ended:
                    if let optionsValue = info[AVAudioSessionInterruptionOptionKey] as? UInt {
                        let options = AVAudioSession.InterruptionOptions(rawValue: optionsValue)
                        if options.contains(.shouldResume) {
                            self.player?.play()
                            self.isPlaying = true
                            self.updateNowPlayingInfo()
                        }
                    }
                @unknown default:
                    break
                }
            }
        }
    }

    private func configureRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()

        center.playCommand.isEnabled = true
        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                if self?.isPlaying == false {
                    self?.togglePlayPause()
                }
            }
            return .success
        }

        center.pauseCommand.isEnabled = true
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                if self?.isPlaying == true {
                    self?.togglePlayPause()
                }
            }
            return .success
        }

        center.togglePlayPauseCommand.isEnabled = true
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                self?.togglePlayPause()
            }
            return .success
        }

        center.nextTrackCommand.isEnabled = true
        center.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                self?.skipNext()
            }
            return .success
        }

        center.previousTrackCommand.isEnabled = true
        center.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                self?.skipPrevious()
            }
            return .success
        }

        center.changePlaybackPositionCommand.isEnabled = true
        center.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let positionEvent = event as? MPChangePlaybackPositionCommandEvent else {
                return .commandFailed
            }
            Task { @MainActor in
                self?.seek(to: positionEvent.positionTime)
            }
            return .success
        }
    }

    private func updateNowPlayingInfo(artworkImage: UIImage? = nil) {
        guard let track = currentTrack else {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            return
        }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: track.title,
            MPMediaItemPropertyArtist: track.artist,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: currentTime,
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0
        ]
        if !track.album.isEmpty {
            info[MPMediaItemPropertyAlbumTitle] = track.album
        }
        if let image = artworkImage ?? artworkImageCache[track.id] {
            info[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: image.size) { _ in image }
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    private func loadArtworkForLockScreen(_ track: Track) {
        if let cached = artworkImageCache[track.id] {
            updateNowPlayingInfo(artworkImage: cached)
            return
        }
        if let localURL = track.resolvedLocalArtworkURL,
           let data = try? Data(contentsOf: localURL),
           let image = UIImage(data: data) {
            artworkImageCache[track.id] = image
            updateNowPlayingInfo(artworkImage: image)
            return
        }
        guard let remoteURL = track.artworkRemoteURL else { return }
        Task {
            do {
                let (data, _) = try await URLSession.shared.data(from: remoteURL)
                if let image = UIImage(data: data) {
                    artworkImageCache[track.id] = image
                    if currentTrack?.id == track.id {
                        updateNowPlayingInfo(artworkImage: image)
                    }
                }
            } catch {
                // Non-critical for playback
            }
        }
    }
}
