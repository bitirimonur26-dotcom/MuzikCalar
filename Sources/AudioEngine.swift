import Foundation
import AVFoundation
import MediaPlayer
import SwiftUI
import UIKit

// MARK: - Models

struct Song: Identifiable, Codable, Equatable {
    let id: UUID
    let fileName: String
    var title: String
    var artist: String
    var duration: TimeInterval
    var dateAdded: Date
    var folderCategory: String
    var playCount: Int
    var isDemoted: Bool

    var fileURL: URL {
        let fm = FileManager.default
        let fmMgr = ProStudyoFolderManager.shared
        let candidates = [
            fmMgr.songsFolderURL.appendingPathComponent(fileName),
            fmMgr.beatsFolderURL.appendingPathComponent(fileName),
            AudioEngine.musicDirectory.appendingPathComponent(fileName)
        ]
        for url in candidates where fm.fileExists(atPath: url.path) {
            return url
        }
        return folderCategory == "Beat"
            ? fmMgr.beatsFolderURL.appendingPathComponent(fileName)
            : fmMgr.songsFolderURL.appendingPathComponent(fileName)
    }

    init(id: UUID = UUID(), fileName: String, title: String, artist: String = "Bilinmeyen Sanatçı", duration: TimeInterval = 0, dateAdded: Date = Date(), folderCategory: String = "Şarkılar", playCount: Int = 0, isDemoted: Bool = false) {
        self.id = id
        self.fileName = fileName
        self.title = title
        self.artist = artist
        self.duration = duration
        self.dateAdded = dateAdded
        self.folderCategory = folderCategory
        self.playCount = playCount
        self.isDemoted = isDemoted
    }

    enum CodingKeys: String, CodingKey {
        case id, fileName, title, artist, duration, dateAdded, folderCategory, playCount, isDemoted
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        fileName = try c.decode(String.self, forKey: .fileName)
        title = try c.decode(String.self, forKey: .title)
        artist = try c.decodeIfPresent(String.self, forKey: .artist) ?? "Bilinmeyen Sanatçı"
        duration = try c.decodeIfPresent(TimeInterval.self, forKey: .duration) ?? 0
        dateAdded = try c.decodeIfPresent(Date.self, forKey: .dateAdded) ?? Date()
        folderCategory = try c.decodeIfPresent(String.self, forKey: .folderCategory) ?? "Şarkılar"
        playCount = try c.decodeIfPresent(Int.self, forKey: .playCount) ?? 0
        isDemoted = try c.decodeIfPresent(Bool.self, forKey: .isDemoted) ?? false
    }
}

struct Playlist: Identifiable, Codable, Equatable {
    let id: UUID
    var name: String
    var songFileNames: [String]
    var createdAt: Date
    var icon: String
    var colorHex: String
    var patternRaw: String

    init(id: UUID = UUID(), name: String, songFileNames: [String] = [], createdAt: Date = Date(), icon: String = "🎧", colorHex: String = "#F55C73", patternRaw: String = "Gradyan") {
        self.id = id
        self.name = name
        self.songFileNames = songFileNames
        self.createdAt = createdAt
        self.icon = icon
        self.colorHex = colorHex
        self.patternRaw = patternRaw
    }

    enum CodingKeys: String, CodingKey {
        case id, name, songFileNames, createdAt, icon, colorHex, patternRaw
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try c.decode(String.self, forKey: .name)
        songFileNames = try c.decodeIfPresent([String].self, forKey: .songFileNames) ?? []
        createdAt = try c.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
        icon = try c.decodeIfPresent(String.self, forKey: .icon) ?? "🎧"
        colorHex = try c.decodeIfPresent(String.self, forKey: .colorHex) ?? "#F55C73"
        patternRaw = try c.decodeIfPresent(String.self, forKey: .patternRaw) ?? "Gradyan"
    }
}

struct PlaylistBackup: Codable {
    var version: Int = 3
    var exportedAt: Date = Date()
    var playlists: [Playlist]
    var favoriteFileNames: [String]
}

struct LyricLine: Identifiable, Equatable {
    let id = UUID()
    let time: TimeInterval
    let text: String
}

struct EQPreset: Identifiable, Equatable {
    let id = UUID()
    let name: String
    let gains: [Float] // 60Hz, 230Hz, 910Hz, 4kHz, 14kHz
}

enum LibrarySortOption: String, CaseIterable, Identifiable {
    case artist = "Sanatçı"
    case titleAZ = "A–Z (Şarkı)"
    case newest = "En Yeni"
    case mostPlayed = "En Çok Dinlenen"
    var id: String { rawValue }
}

enum RepeatMode: String, CaseIterable {
    case off = "Kapalı"
    case all = "Tümü"
    case one = "Tek Şarkı"

    var icon: String {
        switch self {
        case .off: return "repeat"
        case .all: return "repeat"
        case .one: return "repeat.1"
        }
    }
}

// MARK: - AudioEngine

final class AudioEngine: NSObject, ObservableObject {
    static let musicDirectory: URL = {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = docs.appendingPathComponent("MusicFiles", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }()

    // MARK: Published State
    @Published var songs: [Song] = []
    @Published var playlists: [Playlist] = []
    @Published var favoriteFileNames: Set<String> = []
    @Published var upNextQueue: [Song] = []
    @Published var sortOption: LibrarySortOption = .newest

    @Published var currentSong: Song?
    @Published var currentArtwork: UIImage?
    @Published var isPlaying: Bool = false
    @Published var currentTime: TimeInterval = 0
    @Published var duration: TimeInterval = 0
    @Published var formatBadge: String = ""

    @Published var isShuffle: Bool = false
    @Published var repeatMode: RepeatMode = .off
    @Published var playbackRate: Float = 1.0
    @Published var crossfadeDuration: Double = 0.0

    // A-B Loop (Stüdyo & Prova için)
    @Published var abLoopStart: TimeInterval? = nil
    @Published var abLoopEnd: TimeInterval? = nil
    @Published var isABLoopEnabled: Bool = false

    // Active Output Route (Tek tuşla cihaz değişimi göstergesi)
    @Published var currentOutputName: String = "iPhone"
    @Published var currentOutputIcon: String = "iphone"

    // EQ
    @Published var eqEnabled: Bool = true
    @Published var vocalReductionAmount: Float = 0.0 // 0.0...1.0 Karaoke vokal kısma
    @Published var playCounts: [String: Int] = [:]
    @Published var libraryFilter: String = "Tümü"
    @Published var eqGains: [Float] = [0, 0, 0, 0, 0]
    @Published var selectedPresetName: String = "Düz (Flat)"

    // Sleep Timer
    @Published var sleepTimerRemaining: TimeInterval? = nil
    @Published var stopAfterCurrentTrack: Bool = false

    // Synced Lyrics
    @Published var lyrics: [LyricLine] = []

    // Status Banner
    @Published var statusMessage: String? = nil

    // EQ Presets (10 genre presets: 60Hz, 230Hz, 910Hz, 4kHz, 14kHz)
    static let eqFrequencies: [Float] = [60, 230, 910, 4000, 14000]
    static let eqPresetList: [EQPreset] = [
        EQPreset(name: "Düz (Flat)", gains: [0, 0, 0, 0, 0]),
        EQPreset(name: "Pop", gains: [1, 2, 0, 2, 2]),
        EQPreset(name: "Rock / Metal", gains: [4, 1, -2, 3, 3]),
        EQPreset(name: "Hip-Hop / Rap", gains: [5, 2, -1, 1, 2]),
        EQPreset(name: "Elektronik / EDM", gains: [4, 0, -2, 2, 4]),
        EQPreset(name: "Jazz", gains: [2, 1, 1, 2, 2]),
        EQPreset(name: "Klasik", gains: [0, 0, 2, 1, 2]),
        EQPreset(name: "Akustik", gains: [2, 1, 1, 3, 2]),
        EQPreset(name: "Bas Güçlü", gains: [5, 3, -1, -1, 0]),
        EQPreset(name: "Vokal / Podcast", gains: [-3, -1, 3, 4, 1])
    ]

    // MARK: Private Audio Graph
    private let engine = AVAudioEngine()
    private let playerNode = AVAudioPlayerNode()
    private let timePitch = AVAudioUnitTimePitch()
    private let eqNode = AVAudioUnitEQ(numberOfBands: 5)
    private let vocalNotchEQ = AVAudioUnitEQ(numberOfBands: 3)
    private var hasCountedCurrentPlayback: Bool = false
    private let playCountsKey = "mc_play_counts_85_v2"

    private var audioFile: AVAudioFile?
    private var sampleRate: Double = 44100.0
    private var totalFrames: AVAudioFramePosition = 0
    private var seekFrameOffset: AVAudioFramePosition = 0
    private var playbackGeneration: Int = 0
    private var isRecoveringRoute: Bool = false
    private var isCrossfadingOut: Bool = false

    private var progressTimer: Timer?
    private var sleepTimer: Timer?

    private let metadataKey = "mc_saved_songs_v2"
    private let playlistsKey = "mc_saved_playlists_v2"
    private let favoritesKey = "mc_saved_favorites_v2"
    private let lastTrackKey = "mc_last_track_filename"
    private let lastPosKey = "mc_last_track_position"
    private let eqGainsKey = "mc_eq_gains"
    private let eqEnabledKey = "mc_eq_enabled"
    private let eqPresetKey = "mc_eq_preset"

    // MARK: Init

    override init() {
        super.init()
        configureAudioSession()
        setupAudioGraph()
        setupRemoteCommandCenter()
        setupNotifications()
        loadPersistedSettings()
        refreshLibrary()
        restoreLastPlayedTrack()
        updateCurrentOutputRoute()
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
        progressTimer?.invalidate()
        sleepTimer?.invalidate()
    }

    // MARK: Audio Session & Graph

    func configureAudioSession(forRecording: Bool = false) {
        let session = AVAudioSession.sharedInstance()
        do {
            if forRecording {
                try session.setCategory(
                    .playAndRecord,
                    mode: .default,
                    options: [.defaultToSpeaker, .allowBluetooth, .allowBluetoothA2DP]
                )
            } else {
                try session.setCategory(.playback, mode: .default, options: [])
            }
            try session.setActive(true)
        } catch {
            print("AVAudioSession error: \(error)")
        }
        updateCurrentOutputRoute()
    }

    private func setupAudioGraph() {
        engine.attach(playerNode)
        engine.attach(timePitch)
        engine.attach(eqNode)
        engine.attach(vocalNotchEQ)
        configureVocalNotchBands()

        for (index, freq) in Self.eqFrequencies.enumerated() {
            let band = eqNode.bands[index]
            band.filterType = .parametric
            band.frequency = freq
            band.bandwidth = 1.0
            band.gain = eqGains[index]
            band.bypass = !eqEnabled
        }

        connectGraph(format: nil)
    }

    private func connectGraph(format: AVAudioFormat?) {
        engine.disconnectNodeOutput(playerNode)
        engine.disconnectNodeOutput(timePitch)
        engine.disconnectNodeOutput(eqNode)

        engine.connect(playerNode, to: timePitch, format: format)
        engine.connect(timePitch, to: eqNode, format: format)
        engine.connect(eqNode, to: engine.mainMixerNode, format: format)
    }

    private func ensureEngineRunning() {
        if !engine.isRunning {
            do {
                engine.prepare()
                try engine.start()
            } catch {
                print("Engine start failed: \(error)")
            }
        }
    }

    // MARK: Notifications (Bluetooth Fix #1 & Control Center Fix #2)

    private func setupNotifications() {
        let nc = NotificationCenter.default
        nc.addObserver(self, selector: #selector(handleAudioInterruption(_:)), name: AVAudioSession.interruptionNotification, object: nil)
        nc.addObserver(self, selector: #selector(handleRouteChange(_:)), name: AVAudioSession.routeChangeNotification, object: nil)
        nc.addObserver(self, selector: #selector(handleEngineConfigChange(_:)), name: .AVAudioEngineConfigurationChange, object: engine)
        nc.addObserver(self, selector: #selector(handleAppStateChange), name: UIApplication.willEnterForegroundNotification, object: nil)
        nc.addObserver(self, selector: #selector(handleAppStateChange), name: UIApplication.didEnterBackgroundNotification, object: nil)
    }

    @objc private func handleAppStateChange() {
        DispatchQueue.main.async {
            self.updateCurrentOutputRoute()
            self.updateNowPlayingInfo()
        }
    }

    @objc private func handleAudioInterruption(_ notification: Notification) {
        guard let info = notification.userInfo,
              let typeValue = info[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: typeValue) else { return }

        DispatchQueue.main.async {
            if type == .began {
                if self.isPlaying {
                    self.pause()
                }
            } else if type == .ended {
                let optionsValue = info[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
                let options = AVAudioSession.InterruptionOptions(rawValue: optionsValue)
                if options.contains(.shouldResume), self.currentSong != nil {
                    self.recoverPlaybackAfterRouteOrConfigChange(resumeAt: self.currentTime)
                }
            }
        }
    }

    @objc private func handleRouteChange(_ notification: Notification) {
        guard let info = notification.userInfo,
              let reasonValue = info[AVAudioSessionRouteChangeReasonKey] as? UInt,
              let reason = AVAudioSession.RouteChangeReason(rawValue: reasonValue) else { return }

        DispatchQueue.main.async {
            self.updateCurrentOutputRoute()

            switch reason {
            case .oldDeviceUnavailable:
                // Kulaklık çekildi / Bluetooth koptu -> güvenli şekilde duraklat
                if self.isPlaying {
                    self.pause()
                }
            case .newDeviceAvailable, .categoryChange, .override, .routeConfigurationChange:
                // Yeni Bluetooth kulaklık/hoparlör bağlandı veya çıkış kaynağı değiştirildi
                if self.isPlaying {
                    let resumePoint = self.currentTime
                    self.recoverPlaybackAfterRouteOrConfigChange(resumeAt: resumePoint)
                } else {
                    self.updateNowPlayingInfo()
                }
            default:
                self.updateNowPlayingInfo()
            }
        }
    }

    @objc private func handleEngineConfigChange(_ notification: Notification) {
        DispatchQueue.main.async {
            self.updateCurrentOutputRoute()
            if self.isPlaying {
                let resumePoint = self.currentTime
                self.recoverPlaybackAfterRouteOrConfigChange(resumeAt: resumePoint)
            } else {
                self.updateNowPlayingInfo()
            }
        }
    }

    /// Bluetooth bağlandığında veya donanım örnekleme hızı değiştiğinde
    /// AVAudioEngine'i ve AVAudioPlayerNode segmentini mevcut saniyeden temizce yeniden başlatır.
    private func recoverPlaybackAfterRouteOrConfigChange(resumeAt time: TimeInterval) {
        guard !isRecoveringRoute, let file = audioFile else { return }
        isRecoveringRoute = true

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) { [weak self] in
            guard let self = self else { return }
            defer { self.isRecoveringRoute = false }

            self.configureAudioSession()
            self.playerNode.stop()
            self.engine.stop()
            self.connectGraph(format: file.processingFormat)
            self.applyEQSettings()
            self.timePitch.rate = self.playbackRate
            self.ensureEngineRunning()

            if self.isPlaying {
                self.scheduleAndPlay(from: time)
            }
            self.updateNowPlayingInfo()
        }
    }

    func updateCurrentOutputRoute() {
        let outputs = AVAudioSession.sharedInstance().currentRoute.outputs
        guard let output = outputs.first else {
            currentOutputName = "iPhone"
            currentOutputIcon = "iphone"
            return
        }
        currentOutputName = output.portName
        switch output.portType {
        case .bluetoothA2DP, .bluetoothLE, .bluetoothHFP:
            currentOutputIcon = "headphones"
        case .airPlay:
            currentOutputIcon = "airplayaudio"
        case .carAudio:
            currentOutputIcon = "car.fill"
        case .headphones, .usbAudio:
            currentOutputIcon = "headphones"
        case .builtInSpeaker, .builtInReceiver:
            currentOutputIcon = "iphone"
        default:
            currentOutputIcon = "hifispeaker.fill"
        }
    }

    // MARK: Remote Command Center & Now Playing (Fix #2)

    private func setupRemoteCommandCenter() {
        let center = MPRemoteCommandCenter.shared()

        center.playCommand.isEnabled = true
        center.playCommand.addTarget { [weak self] _ in
            guard let self = self else { return .commandFailed }
            DispatchQueue.main.async { self.play() }
            return .success
        }

        center.pauseCommand.isEnabled = true
        center.pauseCommand.addTarget { [weak self] _ in
            guard let self = self else { return .commandFailed }
            DispatchQueue.main.async { self.pause() }
            return .success
        }

        center.togglePlayPauseCommand.isEnabled = true
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            guard let self = self else { return .commandFailed }
            DispatchQueue.main.async { self.togglePlayPause() }
            return .success
        }

        center.nextTrackCommand.isEnabled = true
        center.nextTrackCommand.addTarget { [weak self] _ in
            guard let self = self else { return .commandFailed }
            DispatchQueue.main.async { self.nextTrack() }
            return .success
        }

        center.previousTrackCommand.isEnabled = true
        center.previousTrackCommand.addTarget { [weak self] _ in
            guard let self = self else { return .commandFailed }
            DispatchQueue.main.async { self.previousTrack() }
            return .success
        }

        center.changePlaybackPositionCommand.isEnabled = true
        center.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let self = self,
                  let posEvent = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            DispatchQueue.main.async { self.seek(to: posEvent.positionTime) }
            return .success
        }
    }

    func updateNowPlayingInfo() {
        let center = MPNowPlayingInfoCenter.default()
        guard let song = currentSong else {
            center.nowPlayingInfo = nil
            center.playbackState = .stopped
            return
        }

        var info: [String: Any] = [
            MPMediaItemPropertyTitle: song.title,
            MPMediaItemPropertyArtist: song.artist,
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: currentTime,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? Double(playbackRate) : 0.0,
            MPNowPlayingInfoPropertyDefaultPlaybackRate: Double(playbackRate)
        ]

        if let art = currentArtwork {
            let artwork = MPMediaItemArtwork(boundsSize: art.size) { _ in art }
            info[MPMediaItemPropertyArtwork] = artwork
        }

        center.nowPlayingInfo = info
        // KRİTİK DÜZELTME: Denetim Merkezi & Kilit Ekranı durumunu açıkça senkronla
        center.playbackState = isPlaying ? .playing : .paused
    }

    // MARK: Playback Core

    func playSong(_ song: Song, startAt: TimeInterval = 0) {
        guard FileManager.default.fileExists(atPath: song.fileURL.path) else {
            showStatus("Dosya bulunamadı: \(song.fileName)")
            return
        }

        do {
            let file = try AVAudioFile(forReading: song.fileURL)
            self.audioFile = file
            self.sampleRate = file.processingFormat.sampleRate
            self.totalFrames = file.length
            self.duration = Double(file.length) / sampleRate
            self.currentSong = song
            self.currentTime = startAt
            self.isCrossfadingOut = false
        hasCountedCurrentPlayback = false
            self.abLoopStart = nil
            self.abLoopEnd = nil
            self.isABLoopEnabled = false

            let ext = song.fileURL.pathExtension.uppercased()
            let khz = String(format: "%.1f kHz", sampleRate / 1000.0)
            self.formatBadge = "\(ext) · \(khz)"

            self.currentArtwork = extractArtwork(from: song.fileURL)
            self.loadLyrics(for: song)

            configureAudioSession()
            playerNode.stop()
            engine.stop()
            connectGraph(format: file.processingFormat)
            applyEQSettings()
            timePitch.rate = playbackRate
            ensureEngineRunning()

            scheduleAndPlay(from: startAt)
            saveLastPlayedTrack()
        } catch {
            showStatus("Parça açılamadı: \(error.localizedDescription)")
        }
    }

    private func scheduleAndPlay(from time: TimeInterval) {
        guard let file = audioFile else { return }
        let clampedTime = max(0, min(time, max(0, duration - 0.05)))
        let startFrame = AVAudioFramePosition(clampedTime * sampleRate)
        let remainingFrames = totalFrames - startFrame

        guard remainingFrames > 0 else {
            handleTrackFinished()
            return
        }

        playbackGeneration += 1
        let gen = playbackGeneration

        playerNode.stop()
        seekFrameOffset = startFrame
        currentTime = clampedTime

        ensureEngineRunning()

        playerNode.scheduleSegment(
            file,
            startingFrame: startFrame,
            frameCount: AVAudioFrameCount(remainingFrames),
            at: nil
        ) { [weak self] in
            DispatchQueue.main.async {
                guard let self = self, self.playbackGeneration == gen, self.isPlaying else { return }
                self.handleTrackFinished()
            }
        }

        if crossfadeDuration > 0 && clampedTime < 0.2 {
            engine.mainMixerNode.outputVolume = 0.05
            playerNode.play()
            fadeVolume(to: 1.0, duration: min(crossfadeDuration * 0.5, 2.0))
        } else {
            engine.mainMixerNode.outputVolume = 1.0
            playerNode.play()
        }

        isPlaying = true
        startProgressTimer()
        updateNowPlayingInfo()
    }

    func togglePlayPause() {
        if isPlaying {
            pause()
        } else {
            play()
        }
    }

    func play() {
        if currentSong == nil {
            if let first = sortedSongs.first {
                playSong(first)
            }
            return
        }
        guard audioFile != nil else {
            if let song = currentSong { playSong(song, startAt: currentTime) }
            return
        }
        configureAudioSession()
        if !engine.isRunning {
            ensureEngineRunning()
            scheduleAndPlay(from: currentTime)
        } else {
            if !playerNode.isPlaying {
                scheduleAndPlay(from: currentTime)
            } else {
                isPlaying = true
                startProgressTimer()
                updateNowPlayingInfo()
            }
        }
    }

    func pause() {
        playbackGeneration += 1
        updateCurrentTimeFromNode()
        playerNode.pause()
        isPlaying = false
        stopProgressTimer()
        saveLastPlayedTrack()
        updateNowPlayingInfo()
    }

    func seek(to time: TimeInterval) {
        let clamped = max(0, min(time, duration))
        currentTime = clamped
        if isPlaying {
            scheduleAndPlay(from: clamped)
        } else {
            seekFrameOffset = AVAudioFramePosition(clamped * sampleRate)
            saveLastPlayedTrack()
            updateNowPlayingInfo()
        }
    }

    func skip(by seconds: TimeInterval) {
        seek(to: currentTime + seconds)
    }

    func nextTrack() {
        if !upNextQueue.isEmpty {
            let next = upNextQueue.removeFirst()
            playSong(next)
            return
        }
        let list = sortedSongs
        guard !list.isEmpty else { return }
        if isShuffle {
            let candidates = list.filter { $0.id != currentSong?.id }
            if let randomSong = candidates.randomElement() ?? list.first {
                playSong(randomSong)
            }
            return
        }
        if let current = currentSong, let idx = list.firstIndex(where: { $0.id == current.id }) {
            let nextIdx = (idx + 1) % list.count
            playSong(list[nextIdx])
        } else if let first = list.first {
            playSong(first)
        }
    }

    func previousTrack() {
        if currentTime > 3.0 {
            seek(to: 0)
            return
        }
        let list = sortedSongs
        guard !list.isEmpty else { return }
        if let current = currentSong, let idx = list.firstIndex(where: { $0.id == current.id }) {
            let prevIdx = (idx - 1 + list.count) % list.count
            playSong(list[prevIdx])
        } else if let first = list.first {
            playSong(first)
        }
    }

    private func handleTrackFinished() {
        if stopAfterCurrentTrack {
            stopAfterCurrentTrack = false
            pause()
            currentTime = 0
            updateNowPlayingInfo()
            return
        }

        if repeatMode == .one, let song = currentSong {
            playSong(song, startAt: 0)
            return
        }

        if !upNextQueue.isEmpty {
            nextTrack()
            return
        }

        let list = sortedSongs
        if let current = currentSong, let idx = list.firstIndex(where: { $0.id == current.id }) {
            if idx + 1 < list.count || repeatMode == .all || isShuffle {
                nextTrack()
            } else {
                pause()
                currentTime = 0
                updateNowPlayingInfo()
            }
        }
    }

    private func startProgressTimer() {
        stopProgressTimer()
        progressTimer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
            guard let self = self, self.isPlaying else { return }
            self.updateCurrentTimeFromNode()

            // %85+ Dinleme Sayacı Kuralı (Oturumda 1 kez +1)
            if !self.hasCountedCurrentPlayback,
               self.duration > 5,
               (self.currentTime / self.duration) >= 0.85,
               let cur = self.currentSong {
                self.hasCountedCurrentPlayback = true
                self.incrementPlayCount(for: cur)
            }

            // A-B Loop kontrolü
            if self.isABLoopEnabled,
               let start = self.abLoopStart,
               let end = self.abLoopEnd,
               end > start + 0.5,
               self.currentTime >= end {
                self.seek(to: start)
                return
            }

            // Crossfade fade-out kontrolü
            if self.crossfadeDuration > 0,
               !self.isCrossfadingOut,
               self.duration > self.crossfadeDuration + 2,
               self.currentTime >= self.duration - self.crossfadeDuration {
                self.isCrossfadingOut = true
                self.fadeVolume(to: 0.05, duration: self.crossfadeDuration)
            }
        }
    }

    private func stopProgressTimer() {
        progressTimer?.invalidate()
        progressTimer = nil
    }

    private func updateCurrentTimeFromNode() {
        guard let nodeTime = playerNode.lastRenderTime,
              let playerTime = playerNode.playerTime(forNodeTime: nodeTime) else { return }
        let elapsed = Double(seekFrameOffset + playerTime.sampleTime) / sampleRate
        if elapsed >= 0 && elapsed <= duration + 0.5 {
            currentTime = min(elapsed, duration)
        }
    }

    private func fadeVolume(to target: Float, duration: Double) {
        let steps = 20
        let interval = max(0.02, duration / Double(steps))
        let startVol = engine.mainMixerNode.outputVolume
        let delta = (target - startVol) / Float(steps)
        for i in 1...steps {
            DispatchQueue.main.asyncAfter(deadline: .now() + interval * Double(i)) { [weak self] in
                guard let self = self else { return }
                self.engine.mainMixerNode.outputVolume = max(0.0, min(1.0, startVol + delta * Float(i)))
            }
        }
    }

    // MARK: A-B Loop Controls

    func setABLoopPoint() {
        if abLoopStart == nil {
            abLoopStart = currentTime
            abLoopEnd = nil
            isABLoopEnabled = false
            showStatus("A noktası ayarlandı (\(Self.formatTime(currentTime)))")
        } else if abLoopEnd == nil {
            if currentTime > (abLoopStart ?? 0) + 0.5 {
                abLoopEnd = currentTime
                isABLoopEnabled = true
                showStatus("A–B Döngü aktif")
            } else {
                showStatus("B noktası A'dan sonra olmalı")
            }
        } else {
            clearABLoop()
        }
    }

    func clearABLoop() {
        abLoopStart = nil
        abLoopEnd = nil
        isABLoopEnabled = false
    }

    // MARK: Speed & EQ

    func setPlaybackRate(_ rate: Float) {
        playbackRate = max(0.5, min(2.0, rate))
        timePitch.rate = playbackRate
        updateNowPlayingInfo()
    }

    func applyEQPreset(_ preset: EQPreset) {
        selectedPresetName = preset.name
        eqGains = preset.gains
        applyEQSettings()
        saveEQSettings()
    }

    func setEQBand(index: Int, gain: Float) {
        guard index >= 0 && index < 5 else { return }
        eqGains[index] = gain
        selectedPresetName = "Özel"
        applyEQSettings()
        saveEQSettings()
    }

    func toggleEQ(_ enabled: Bool) {
        eqEnabled = enabled
        applyEQSettings()
        saveEQSettings()
    }

    private func applyEQSettings() {
        let maxBoost = eqGains.max() ?? 0
        // Clipping (bozulma) koruması
        eqNode.globalGain = eqEnabled && maxBoost > 0 ? -maxBoost * 0.6 : 0
        for i in 0..<5 {
            eqNode.bands[i].gain = eqGains[i]
            eqNode.bands[i].bypass = !eqEnabled
        }
    }

    // MARK: Sleep Timer

    func startSleepTimer(minutes: Int) {
        cancelSleepTimer()
        sleepTimerRemaining = TimeInterval(minutes * 60)
        sleepTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self = self, let rem = self.sleepTimerRemaining else { return }
            if rem <= 1 {
                self.cancelSleepTimer()
                self.pause()
            } else {
                self.sleepTimerRemaining = rem - 1
            }
        }
    }

    func cancelSleepTimer() {
        sleepTimer?.invalidate()
        sleepTimer = nil
        sleepTimerRemaining = nil
        stopAfterCurrentTrack = false
    }

    // MARK: Library Management

    var sortedSongs: [Song] {
        let filtered: [Song]
        if libraryFilter == "Şarkılar" {
            filtered = songs.filter { $0.folderCategory == "Şarkılar" }
        } else if libraryFilter == "Beatler" {
            filtered = songs.filter { $0.folderCategory == "Beat" }
        } else {
            filtered = songs
        }
        return filtered.sorted { a, b in
            if a.isDemoted != b.isDemoted { return !a.isDemoted }
            switch sortOption {
            case .newest:
                return a.dateAdded > b.dateAdded
            case .titleAZ:
                return a.title.localizedCaseInsensitiveCompare(b.title) == .orderedAscending
            case .artist:
                return a.artist.localizedCaseInsensitiveCompare(b.artist) == .orderedAscending
            case .mostPlayed:
                let pa = playCounts[a.fileName] ?? a.playCount
                let pb = playCounts[b.fileName] ?? b.playCount
                if pa != pb { return pa > pb }
                return a.dateAdded > b.dateAdded
            }
        }
    }

    func playCount(for song: Song) -> Int {
        playCounts[song.fileName] ?? song.playCount
    }

    func incrementPlayCount(for song: Song) {
        let next = (playCounts[song.fileName] ?? song.playCount) + 1
        playCounts[song.fileName] = next
        if let idx = songs.firstIndex(where: { $0.id == song.id }) {
            songs[idx].playCount = next
        }
        UserDefaults.standard.set(playCounts, forKey: playCountsKey)
        saveSongs()
    }

    func moveSongToBottom(_ song: Song) {
        guard let idx = songs.firstIndex(where: { $0.id == song.id }) else { return }
        var item = songs.remove(at: idx)
        item.isDemoted = true
        songs.append(item)
        saveSongs()
        showStatus("\(item.title) listenin en altına alındı")
    }

    func setVocalReduction(_ amount: Float) {
        vocalReductionAmount = max(0.0, min(1.0, amount))
        configureVocalNotchBands()
    }

    private func configureVocalNotchBands() {
        let active = vocalReductionAmount > 0.01
        vocalNotchEQ.bypass = !active
        let freqs: [Float] = [380, 1450, 3200]
        let bws: [Float] = [1.0, 1.3, 1.1]
        let maxCut: [Float] = [-10, -18, -14]
        for i in 0..<3 {
            let band = vocalNotchEQ.bands[i]
            band.filterType = .parametric
            band.frequency = freqs[i]
            band.bandwidth = bws[i]
            band.gain = maxCut[i] * vocalReductionAmount
            band.bypass = !active
        }
    }

    func updatePlaylistAppearance(id: UUID, name: String, icon: String, colorHex: String, patternRaw: String) {
        guard let idx = playlists.firstIndex(where: { $0.id == id }) else { return }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { playlists[idx].name = trimmed }
        playlists[idx].icon = icon
        playlists[idx].colorHex = colorHex
        playlists[idx].patternRaw = patternRaw
        savePlaylists()
        showStatus("Liste görünümü güncellendi")
    }

    func createPlaylist(name: String, icon: String, colorHex: String, patternRaw: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        playlists.append(Playlist(name: trimmed, icon: icon, colorHex: colorHex, patternRaw: patternRaw))
        savePlaylists()
        showStatus("\(trimmed) listesi oluşturuldu")
    }

    func refreshLibrary() {
        let allowedExts: Set<String> = ["mp3", "flac", "wav", "m4a", "aac", "aiff", "caf"]
        let savedMap = Dictionary(uniqueKeysWithValues: loadSavedSongs().map { ($0.fileName, $0) })

        ProStudyoFolderManager.shared.ensureFolderStructure()
        let scanSources: [(URL, String)] = [
            (ProStudyoFolderManager.shared.songsFolderURL, "Şarkılar"),
            (ProStudyoFolderManager.shared.beatsFolderURL, "Beat"),
            (Self.musicDirectory, "Şarkılar")
        ]

        var loaded: [Song] = []
        var seenNames: Set<String> = []
        for (dirURL, category) in scanSources {
            let files = (try? FileManager.default.contentsOfDirectory(
                at: dirURL,
                includingPropertiesForKeys: [.creationDateKey],
                options: [.skipsHiddenFiles]
            )) ?? []
            for url in files {
                let ext = url.pathExtension.lowercased()
                guard allowedExts.contains(ext) else { continue }
                let fileName = url.lastPathComponent
                guard !seenNames.contains(fileName) else { continue }
                seenNames.insert(fileName)
                if var existing = savedMap[fileName] {
                    existing.folderCategory = category
                    existing.playCount = self.playCounts[fileName] ?? existing.playCount
                    loaded.append(existing)
                } else {
                    let meta = extractMetadata(from: url)
                    let date = (try? url.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? Date()
                    loaded.append(Song(
                        fileName: fileName,
                        title: meta.title,
                        artist: meta.artist,
                        duration: meta.duration,
                        dateAdded: date,
                        folderCategory: category,
                        playCount: self.playCounts[fileName] ?? 0
                    ))
                }
            }
        }

        DispatchQueue.main.async {
            self.songs = loaded
            self.saveSongs()
            if let current = self.currentSong {
                self.loadLyrics(for: current)
            }
        }
    }

    func importFiles(urls: [URL]) {
        var importedCount = 0
        for url in urls {
            let accessed = url.startAccessingSecurityScopedResource()
            defer { if accessed { url.stopAccessingSecurityScopedResource() } }

            let ext = url.pathExtension.lowercased()
            if ext == "lrc" || ext == "txt" || ["mp3", "flac", "wav", "m4a", "aac", "aiff", "caf"].contains(ext) {
                ProStudyoFolderManager.shared.ensureFolderStructure()
                let destDir: URL
                if ext == "lrc" || ext == "txt" {
                    destDir = ProStudyoFolderManager.shared.lyricsFolderURL
                } else if url.lastPathComponent.lowercased().contains("beat") {
                    destDir = ProStudyoFolderManager.shared.beatsFolderURL
                } else {
                    destDir = ProStudyoFolderManager.shared.songsFolderURL
                }
                let dest = destDir.appendingPathComponent(url.lastPathComponent)
                try? FileManager.default.removeItem(at: dest)
                if (try? FileManager.default.copyItem(at: url, to: dest)) != nil {
                    importedCount += 1
                }
            }
        }
        refreshLibrary()
        if importedCount > 0 {
            showStatus("\(importedCount) dosya eklendi")
        }
    }

    func deleteSong(_ song: Song) {
        if currentSong?.id == song.id {
            pause()
            currentSong = nil
            audioFile = nil
            updateNowPlayingInfo()
        }
        try? FileManager.default.removeItem(at: song.fileURL)
        songs.removeAll { $0.id == song.id }
        favoriteFileNames.remove(song.fileName)
        upNextQueue.removeAll { $0.id == song.id }
        for i in playlists.indices {
            playlists[i].songFileNames.removeAll { $0 == song.fileName }
        }
        saveSongs()
        savePlaylists()
        saveFavorites()
    }

    func updateSongMetadata(songId: UUID, newTitle: String, newArtist: String) {
        guard let idx = songs.firstIndex(where: { $0.id == songId }) else { return }
        songs[idx].title = newTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? songs[idx].title : newTitle
        songs[idx].artist = newArtist.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Bilinmeyen Sanatçı" : newArtist
        if currentSong?.id == songId {
            currentSong = songs[idx]
            updateNowPlayingInfo()
        }
        saveSongs()
    }

    // MARK: Favorites & Queue

    func toggleFavorite(_ song: Song) {
        if favoriteFileNames.contains(song.fileName) {
            favoriteFileNames.remove(song.fileName)
        } else {
            favoriteFileNames.insert(song.fileName)
        }
        saveFavorites()
    }

    func isFavorite(_ song: Song) -> Bool {
        favoriteFileNames.contains(song.fileName)
    }

    func playNext(_ song: Song) {
        upNextQueue.insert(song, at: 0)
        showStatus("Sıradaki parça: \(song.title)")
    }

    func addToQueue(_ song: Song) {
        upNextQueue.append(song)
        showStatus("Sıraya eklendi: \(song.title)")
    }

    // MARK: Playlists + Export / Import (Feature #4)

    func createPlaylist(name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        playlists.append(Playlist(name: trimmed))
        savePlaylists()
    }

    func deletePlaylist(_ playlist: Playlist) {
        playlists.removeAll { $0.id == playlist.id }
        savePlaylists()
    }

    func addSong(_ song: Song, to playlistId: UUID) {
        guard let idx = playlists.firstIndex(where: { $0.id == playlistId }) else { return }
        if !playlists[idx].songFileNames.contains(song.fileName) {
            playlists[idx].songFileNames.append(song.fileName)
            savePlaylists()
            showStatus("\"\(playlists[idx].name)\" listesine eklendi")
        }
    }

    func removeSong(_ fileName: String, from playlistId: UUID) {
        guard let idx = playlists.firstIndex(where: { $0.id == playlistId }) else { return }
        playlists[idx].songFileNames.removeAll { $0 == fileName }
        savePlaylists()
    }

    func songsInPlaylist(_ playlist: Playlist) -> [Song] {
        playlist.songFileNames.compactMap { fname in
            songs.first { $0.fileName == fname }
        }
    }

    func exportPlaylistsBackupFile() -> URL? {
        let backup = PlaylistBackup(
            playlists: playlists,
            favoriteFileNames: Array(favoriteFileNames)
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(backup) else { return nil }
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent("ProStudyo_Listeler_Yedek.json")
        do {
            try data.write(to: tempURL, options: .atomic)
            return tempURL
        } catch {
            return nil
        }
    }

    func importPlaylistsBackup(from url: URL) {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }

        let ext = url.pathExtension.lowercased()
        if ext == "m3u" || ext == "m3u8" {
            importM3UPlaylist(from: url)
            return
        }

        guard let data = try? Data(contentsOf: url),
              let backup = try? JSONDecoder().decode(PlaylistBackup.self, from: data) else {
            showStatus("Yedek dosyası okunamadı")
            return
        }

        var addedPlaylists = 0
        for imported in backup.playlists {
            if let existingIdx = playlists.firstIndex(where: { $0.name.lowercased() == imported.name.lowercased() }) {
                for fname in imported.songFileNames where !playlists[existingIdx].songFileNames.contains(fname) {
                    playlists[existingIdx].songFileNames.append(fname)
                }
            } else {
                playlists.append(imported)
                addedPlaylists += 1
            }
        }
        for fav in backup.favoriteFileNames {
            favoriteFileNames.insert(fav)
        }
        savePlaylists()
        saveFavorites()
        showStatus("\(addedPlaylists) yeni liste ve favoriler geri yüklendi")
    }

    private func importM3UPlaylist(from url: URL) {
        guard let text = try? String(contentsOf: url, encoding: .utf8) else {
            showStatus("M3U dosyası okunamadı")
            return
        }
        let name = url.deletingPathExtension().lastPathComponent
        let lines = text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty && !$0.hasPrefix("#") }

        var matchedFiles: [String] = []
        for line in lines {
            let base = URL(fileURLWithPath: line).lastPathComponent
            if let match = songs.first(where: { $0.fileName.lowercased() == base.lowercased() || $0.title.lowercased() == base.lowercased() }) {
                if !matchedFiles.contains(match.fileName) {
                    matchedFiles.append(match.fileName)
                }
            }
        }

        playlists.append(Playlist(name: name, songFileNames: matchedFiles))
        savePlaylists()
        showStatus("\"\(name)\" içe aktarıldı (\(matchedFiles.count) şarkı eşleşti)")
    }

    // MARK: Metadata, Artwork & LRC Lyrics

    private func extractMetadata(from url: URL) -> (title: String, artist: String, duration: TimeInterval) {
        let asset = AVURLAsset(url: url)
        let duration = CMTimeGetSeconds(asset.duration)
        var title = url.deletingPathExtension().lastPathComponent
        var artist = "Bilinmeyen Sanatçı"

        for item in asset.commonMetadata {
            if item.commonKey == .commonKeyTitle, let val = item.stringValue, !val.isEmpty {
                title = val
            } else if item.commonKey == .commonKeyArtist, let val = item.stringValue, !val.isEmpty {
                artist = val
            }
        }
        return (title, artist, duration.isFinite ? duration : 0)
    }

    private func extractArtwork(from url: URL) -> UIImage? {
        let asset = AVURLAsset(url: url)
        for item in asset.commonMetadata {
            if item.commonKey == .commonKeyArtwork, let data = item.dataValue, let img = UIImage(data: data) {
                return img
            }
        }
        return nil
    }

    func loadLyrics(for song: Song) {
        let baseName = song.fileURL.deletingPathExtension().lastPathComponent
        let lrcURL = Self.musicDirectory.appendingPathComponent("\(baseName).lrc")
        guard let content = try? String(contentsOf: lrcURL, encoding: .utf8) else {
            lyrics = []
            return
        }
        lyrics = parseLRC(content)
    }

    private func parseLRC(_ content: String) -> [LyricLine] {
        var result: [LyricLine] = []
        let pattern = #"\[(\d{1,2}):(\d{2})(?:\.(\d{1,3}))?\]\s*(.*)"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }

        for line in content.components(separatedBy: .newlines) {
            let ns = line as NSString
            let range = NSRange(location: 0, length: ns.length)
            if let match = regex.firstMatch(in: line, range: range) {
                let min = Double(ns.substring(with: match.range(at: 1))) ?? 0
                let sec = Double(ns.substring(with: match.range(at: 2))) ?? 0
                var frac: Double = 0
                if match.range(at: 3).location != NSNotFound {
                    let fracStr = ns.substring(with: match.range(at: 3))
                    frac = (Double(fracStr) ?? 0) / (fracStr.count == 3 ? 1000.0 : 100.0)
                }
                let text = ns.substring(with: match.range(at: 4)).trimmingCharacters(in: .whitespaces)
                if !text.isEmpty {
                    result.append(LyricLine(time: min * 60 + sec + frac, text: text))
                }
            }
        }
        return result.sorted { $0.time < $1.time }
    }

    // MARK: Persistence

    private func loadSavedSongs() -> [Song] {
        guard let data = UserDefaults.standard.data(forKey: metadataKey),
              let decoded = try? JSONDecoder().decode([Song].self, from: data) else { return [] }
        return decoded
    }

    private func saveSongs() {
        if let data = try? JSONEncoder().encode(songs) {
            UserDefaults.standard.set(data, forKey: metadataKey)
        }
    }

    private func savePlaylists() {
        if let data = try? JSONEncoder().encode(playlists) {
            UserDefaults.standard.set(data, forKey: playlistsKey)
        }
    }

    private func saveFavorites() {
        UserDefaults.standard.set(Array(favoriteFileNames), forKey: favoritesKey)
    }

    private func saveEQSettings() {
        UserDefaults.standard.set(eqGains, forKey: eqGainsKey)
        UserDefaults.standard.set(eqEnabled, forKey: eqEnabledKey)
        UserDefaults.standard.set(selectedPresetName, forKey: eqPresetKey)
    }

    private func loadPersistedSettings() {
        if let data = UserDefaults.standard.data(forKey: playlistsKey),
           let decoded = try? JSONDecoder().decode([Playlist].self, from: data) {
            playlists = decoded
        }
        if let favs = UserDefaults.standard.stringArray(forKey: favoritesKey) {
            favoriteFileNames = Set(favs)
        }
        if let gains = UserDefaults.standard.array(forKey: eqGainsKey) as? [Float], gains.count == 5 {
            eqGains = gains
        }
        if UserDefaults.standard.object(forKey: eqEnabledKey) != nil {
            eqEnabled = UserDefaults.standard.bool(forKey: eqEnabledKey)
        }
        if let preset = UserDefaults.standard.string(forKey: eqPresetKey) {
            selectedPresetName = preset
        }
        applyEQSettings()
    }

    private func saveLastPlayedTrack() {
        if let song = currentSong {
            UserDefaults.standard.set(song.fileName, forKey: lastTrackKey)
            UserDefaults.standard.set(currentTime, forKey: lastPosKey)
        }
    }

    private func restoreLastPlayedTrack() {
        guard let fname = UserDefaults.standard.string(forKey: lastTrackKey),
              let song = songs.first(where: { $0.fileName == fname }) else { return }
        let savedPos = UserDefaults.standard.double(forKey: lastPosKey)
        currentSong = song
        currentArtwork = extractArtwork(from: song.fileURL)
        duration = song.duration
        currentTime = min(savedPos, song.duration)
        loadLyrics(for: song)
        if let file = try? AVAudioFile(forReading: song.fileURL) {
            audioFile = file
            sampleRate = file.processingFormat.sampleRate
            totalFrames = file.length
            duration = Double(file.length) / sampleRate
            let ext = song.fileURL.pathExtension.uppercased()
            let khz = String(format: "%.1f kHz", sampleRate / 1000.0)
            formatBadge = "\(ext) · \(khz)"
        }
    }

    func showStatus(_ msg: String) {
        DispatchQueue.main.async {
            self.statusMessage = msg
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) {
                if self.statusMessage == msg {
                    self.statusMessage = nil
                }
            }
        }
    }

    static func formatTime(_ time: TimeInterval) -> String {
        guard time.isFinite && time >= 0 else { return "0:00" }
        let total = Int(time)
        let min = total / 60
        let sec = total % 60
        return String(format: "%d:%02d", min, sec)
    }

    static func formatLRCTime(_ time: TimeInterval) -> String {
        guard time.isFinite && time >= 0 else { return "[00:00]" }
        let total = Int(time)
        let min = total / 60
        let sec = total % 60
        return String(format: "[%02d:%02d]", min, sec)
    }
}
