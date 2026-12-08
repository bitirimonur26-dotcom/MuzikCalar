import Foundation
import AVFoundation
import MediaPlayer
import SwiftUI
import UIKit

enum SongSortOrder: String, CaseIterable, Identifiable {
    case newest = "Son Eklenen"
    case titleAZ = "Ad (A-Z)"
    case artistAZ = "Sanatçı (A-Z)"
    case durationDesc = "Süre (Uzun-Kısa)"

    var id: String { rawValue }
}

struct SongItem: Identifiable, Codable, Equatable {
    let id: UUID
    var title: String
    var artist: String
    var fileName: String
    var fileExtension: String
    var duration: TimeInterval
    var isFavorite: Bool
    var lyricsText: String?
    var artworkFileName: String?
    var addedAt: Date?

    var fileURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("MusicFiles")
            .appendingPathComponent(fileName)
    }

    var artworkURL: URL? {
        guard let art = artworkFileName else { return nil }
        return FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("MusicArtworks")
            .appendingPathComponent(art)
    }

    var artworkImage: UIImage? {
        guard let url = artworkURL, let data = try? Data(contentsOf: url) else { return nil }
        return UIImage(data: data)
    }
}

struct PlaylistItem: Identifiable, Codable {
    let id: UUID
    var name: String
    var songIDs: [UUID]
}

struct LyricLine: Identifiable, Equatable {
    let id = UUID()
    let time: TimeInterval
    let text: String
}

struct EQPreset: Identifiable, Equatable {
    let id: String
    let name: String
    let gains: [Float]

    static let frequencies: [Float] = [60, 230, 910, 4000, 14000]
    static let bandLabels: [String] = ["60Hz", "230Hz", "910Hz", "4kHz", "14kHz"]

    static let allPresets: [EQPreset] = [
        EQPreset(id: "flat", name: "Düz (Flat)", gains: [0, 0, 0, 0, 0]),
        EQPreset(id: "pop", name: "Pop", gains: [1, 2, 0, 2, 2]),
        EQPreset(id: "rock", name: "Rock / Metal", gains: [4, 1, -2, 3, 3]),
        EQPreset(id: "hiphop", name: "Hip-Hop / Rap", gains: [5, 2, -1, 1, 2]),
        EQPreset(id: "edm", name: "Elektronik / EDM", gains: [4, 0, -2, 2, 4]),
        EQPreset(id: "jazz", name: "Jazz", gains: [2, 1, 1, 2, 2]),
        EQPreset(id: "classical", name: "Klasik", gains: [0, 0, 2, 1, 2]),
        EQPreset(id: "acoustic", name: "Akustik", gains: [2, 1, 1, 3, 2]),
        EQPreset(id: "bass", name: "Bas Güçlü", gains: [5, 3, -1, -1, 0]),
        EQPreset(id: "vocal", name: "Vokal / Podcast", gains: [-3, -1, 3, 4, 1])
    ]
}

final class MusicPlayerManager: ObservableObject {
    @Published var songs: [SongItem] = []
    @Published var playlists: [PlaylistItem] = []
    @Published var upNextQueue: [SongItem] = []
    @Published var currentSong: SongItem?
    @Published var isPlaying = false
    @Published var currentTime: TimeInterval = 0
    @Published var duration: TimeInterval = 0
    @Published var isShuffle = false
    @Published var isRepeat = false
    @Published var stopAfterCurrentTrack = false
    @Published var sleepRemainingSeconds: Int? = nil
    @Published var selectedPresetID: String = "flat"
    @Published var eqGains: [Float] = [0, 0, 0, 0, 0]
    @Published var parsedLyrics: [LyricLine] = []
    @Published var playbackRate: Float = 1.0
    @Published var crossfadeSeconds: Double = 0
    @Published var sortOrder: SongSortOrder = .newest

    private var activeContextSongs: [SongItem] = []
    private var wasPlayingBeforeInterruption = false
    private var isCrossfadingOut = false

    private let engine = AVAudioEngine()
    private let playerNode = AVAudioPlayerNode()
    private let timePitchNode = AVAudioUnitTimePitch()
    private let eqNode = AVAudioUnitEQ(numberOfBands: 5)
    private var audioFile: AVAudioFile?
    private var sampleRate: Double = 44100
    private var seekOffset: TimeInterval = 0
    private var hasScheduledCurrent = false
    private var playbackToken = UUID()
    private var timer: Timer?
    private var sleepTimer: Timer?
    private var fadeTimer: Timer?

    private let songsKey = "muzikcalar.songs.v1"
    private let playlistsKey = "muzikcalar.playlists.v1"
    private let eqKey = "muzikcalar.eq.v1"
    private let lastSongKey = "muzikcalar.lastSongID.v1"
    private let lastPosKey = "muzikcalar.lastPosition.v1"
    private let crossfadeKey = "muzikcalar.crossfade.v1"
    private let sortKey = "muzikcalar.sort.v1"

    init() {
        setupAudioSession()
        setupEngine()
        setupRemoteCommands()
        setupAudioNotifications()
        loadSavedData()
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
        fadeTimer?.invalidate()
        timer?.invalidate()
        sleepTimer?.invalidate()
    }

    private func setupAudioSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default)
        try? session.setActive(true)
    }

    private func setupAudioNotifications() {
        let nc = NotificationCenter.default
        nc.addObserver(
            self,
            selector: #selector(handleAudioInterruption(_:)),
            name: AVAudioSession.interruptionNotification,
            object: AVAudioSession.sharedInstance()
        )
        nc.addObserver(
            self,
            selector: #selector(handleRouteChange(_:)),
            name: AVAudioSession.routeChangeNotification,
            object: AVAudioSession.sharedInstance()
        )
        nc.addObserver(
            self,
            selector: #selector(handleEngineConfigChange(_:)),
            name: .AVAudioEngineConfigurationChange,
            object: engine
        )
        nc.addObserver(
            self,
            selector: #selector(handleSecondaryAudioHint(_:)),
            name: AVAudioSession.silenceSecondaryAudioHintNotification,
            object: AVAudioSession.sharedInstance()
        )
    }

    @objc private func handleAudioInterruption(_ notification: Notification) {
        guard let info = notification.userInfo,
              let typeValue = info[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: typeValue) else { return }

        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            switch type {
            case .began:
                self.wasPlayingBeforeInterruption = self.isPlaying
                if self.isPlaying {
                    self.playerNode.pause()
                    self.isPlaying = false
                    self.stopTimer()
                    self.saveResumePosition()
                    self.updateNowPlayingInfo()
                }
            case .ended:
                let optionsValue = info[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
                let options = AVAudioSession.InterruptionOptions(rawValue: optionsValue)
                if options.contains(.shouldResume) && self.wasPlayingBeforeInterruption {
                    self.setupAudioSession()
                    if !self.engine.isRunning { try? self.engine.start() }
                    self.playerNode.volume = 1.0
                    self.playerNode.play()
                    self.isPlaying = true
                    self.startTimer()
                    self.updateNowPlayingInfo()
                }
                self.wasPlayingBeforeInterruption = false
            @unknown default:
                break
            }
        }
    }

    @objc private func handleRouteChange(_ notification: Notification) {
        guard let info = notification.userInfo,
              let reasonValue = info[AVAudioSessionRouteChangeReasonKey] as? UInt,
              let reason = AVAudioSession.RouteChangeReason(rawValue: reasonValue) else { return }

        if reason == .oldDeviceUnavailable {
            DispatchQueue.main.async { [weak self] in
                guard let self = self else { return }
                if self.isPlaying {
                    self.playerNode.pause()
                    self.isPlaying = false
                    self.stopTimer()
                    self.saveResumePosition()
                    self.updateNowPlayingInfo()
                }
            }
        }
    }

    @objc private func handleEngineConfigChange(_ notification: Notification) {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            if self.isPlaying && !self.engine.isRunning {
                self.setupAudioSession()
                try? self.engine.start()
                if self.hasScheduledCurrent {
                    self.playerNode.play()
                }
            }
        }
    }

    @objc private func handleSecondaryAudioHint(_ notification: Notification) {
        guard let info = notification.userInfo,
              let typeValue = info[AVAudioSessionSilenceSecondaryAudioHintTypeKey] as? UInt,
              let type = AVAudioSession.SilenceSecondaryAudioHintType(rawValue: typeValue) else { return }

        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            if type == .begin {
                self.playerNode.volume = 0.25
            } else {
                self.playerNode.volume = 1.0
            }
        }
    }

    private func setupEngine() {
        engine.attach(playerNode)
        engine.attach(timePitchNode)
        engine.attach(eqNode)

        timePitchNode.rate = playbackRate

        for i in 0..<5 {
            let band = eqNode.bands[i]
            band.filterType = .parametric
            band.frequency = EQPreset.frequencies[i]
            band.bandwidth = 1.0
            band.gain = eqGains[i]
            band.bypass = false
        }

        engine.connect(playerNode, to: timePitchNode, format: nil)
        engine.connect(timePitchNode, to: eqNode, format: nil)
        engine.connect(eqNode, to: engine.mainMixerNode, format: nil)
        try? engine.start()
    }

    func applyPreset(_ preset: EQPreset) {
        selectedPresetID = preset.id
        eqGains = preset.gains
        syncEQToEngine()
        saveEQ()
    }

    func updateBand(index: Int, gain: Float) {
        guard index >= 0 && index < 5 else { return }
        selectedPresetID = "custom"
        eqGains[index] = gain
        syncEQToEngine()
        saveEQ()
    }

    private func syncEQToEngine() {
        for i in 0..<5 {
            eqNode.bands[i].gain = eqGains[i]
        }
        let maxBoost = eqGains.max() ?? 0
        eqNode.globalGain = maxBoost > 0 ? -min(maxBoost * 0.55, 6.0) : 0
    }

    func setPlaybackRate(_ rate: Float) {
        let clamped = max(0.5, min(rate, 2.0))
        playbackRate = clamped
        timePitchNode.rate = clamped
        updateNowPlayingInfo()
    }

    func skip(by seconds: TimeInterval) {
        guard currentSong != nil, duration > 0 else { return }
        seek(to: currentTime + seconds)
    }

    func setCrossfade(_ seconds: Double) {
        crossfadeSeconds = seconds
        UserDefaults.standard.set(seconds, forKey: crossfadeKey)
    }

    func setSortOrder(_ order: SongSortOrder) {
        sortOrder = order
        UserDefaults.standard.set(order.rawValue, forKey: sortKey)
    }

    func sortedSongs(from source: [SongItem]) -> [SongItem] {
        switch sortOrder {
        case .newest:
            return source.sorted { ($0.addedAt ?? .distantPast) > ($1.addedAt ?? .distantPast) }
        case .titleAZ:
            return source.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
        case .artistAZ:
            return source.sorted { $0.artist.localizedCaseInsensitiveCompare($1.artist) == .orderedAscending }
        case .durationDesc:
            return source.sorted { $0.duration > $1.duration }
        }
    }

    func updateSongMetadata(songID: UUID, title: String, artist: String) {
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanArtist = artist.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanTitle.isEmpty, let idx = songs.firstIndex(where: { $0.id == songID }) else { return }

        songs[idx].title = cleanTitle
        songs[idx].artist = cleanArtist.isEmpty ? "Bilinmeyen Sanatçı" : cleanArtist

        if currentSong?.id == songID {
            currentSong = songs[idx]
            updateNowPlayingInfo()
        }
        if let qIdx = upNextQueue.firstIndex(where: { $0.id == songID }) {
            upNextQueue[qIdx] = songs[idx]
        }
        if let cIdx = activeContextSongs.firstIndex(where: { $0.id == songID }) {
            activeContextSongs[cIdx] = songs[idx]
        }
        saveSongs()
    }

    func importAudioFiles(urls: [URL]) {
        let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("MusicFiles")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

        for url in urls {
            let accessing = url.startAccessingSecurityScopedResource()
            defer { if accessing { url.stopAccessingSecurityScopedResource() } }

            let fileName = url.lastPathComponent
            let destURL = folder.appendingPathComponent(fileName)
            if !FileManager.default.fileExists(atPath: destURL.path) {
                try? FileManager.default.copyItem(at: url, to: destURL)
            }
            registerLocalFile(at: destURL)
        }
    }

    func registerLocalFile(at destURL: URL) {
        let fileName = destURL.lastPathComponent
        if songs.contains(where: { $0.fileName == fileName }) { return }

        var trackDuration: TimeInterval = 0
        if let file = try? AVAudioFile(forReading: destURL) {
            trackDuration = Double(file.length) / file.processingFormat.sampleRate
        }

        let songID = UUID()
        let rawTitle = destURL.deletingPathExtension().lastPathComponent
        let ext = destURL.pathExtension.uppercased()
        let newSong = SongItem(
            id: songID,
            title: rawTitle,
            artist: "Yerel Dosya",
            fileName: fileName,
            fileExtension: ext.isEmpty ? "SES" : ext,
            duration: trackDuration,
            isFavorite: false,
            lyricsText: nil,
            artworkFileName: nil,
            addedAt: Date()
        )
        songs.append(newSong)
        saveSongs()
        extractMetadata(for: songID, url: destURL)
    }

    private func extractMetadata(for songID: UUID, url: URL) {
        Task {
            let asset = AVURLAsset(url: url)
            guard let items = try? await asset.load(.commonMetadata) else { return }

            var foundTitle: String?
            var foundArtist: String?
            var foundArtFile: String?

            if let titleItem = items.first(where: { $0.commonKey == .commonKeyTitle }),
               let val = try? await titleItem.load(.stringValue), !val.isEmpty {
                foundTitle = val
            }
            if let artistItem = items.first(where: { $0.commonKey == .commonKeyArtist }),
               let val = try? await artistItem.load(.stringValue), !val.isEmpty {
                foundArtist = val
            }
            if let artItem = items.first(where: { $0.commonKey == .commonKeyArtwork }),
               let data = try? await artItem.load(.dataValue) {
                let artDir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                    .appendingPathComponent("MusicArtworks")
                try? FileManager.default.createDirectory(at: artDir, withIntermediateDirectories: true)
                let artName = "\(songID.uuidString).jpg"
                let artURL = artDir.appendingPathComponent(artName)
                if (try? data.write(to: artURL)) != nil {
                    foundArtFile = artName
                }
            }

            await MainActor.run {
                guard let idx = self.songs.firstIndex(where: { $0.id == songID }) else { return }
                if let t = foundTitle { self.songs[idx].title = t }
                if let a = foundArtist { self.songs[idx].artist = a }
                if let art = foundArtFile { self.songs[idx].artworkFileName = art }
                if self.currentSong?.id == songID {
                    self.currentSong = self.songs[idx]
                    self.updateNowPlayingInfo()
                }
                self.saveSongs()
            }
        }
    }

    func deleteSong(songID: UUID) {
        guard let idx = songs.firstIndex(where: { $0.id == songID }) else { return }
        let removed = songs[idx]

        if currentSong?.id == songID {
            playbackToken = UUID()
            fadeTimer?.invalidate()
            playerNode.stop()
            stopTimer()
            isPlaying = false
            hasScheduledCurrent = false
            currentSong = nil
            currentTime = 0
            duration = 0
            audioFile = nil
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            UserDefaults.standard.removeObject(forKey: lastSongKey)
        }

        try? FileManager.default.removeItem(at: removed.fileURL)
        if let artURL = removed.artworkURL {
            try? FileManager.default.removeItem(at: artURL)
        }
        songs.remove(at: idx)
        activeContextSongs.removeAll { $0.id == songID }
        upNextQueue.removeAll { $0.id == songID }
        for pIdx in playlists.indices {
            playlists[pIdx].songIDs.removeAll { $0 == songID }
        }
        saveSongs()
        savePlaylists()
    }

    func attachLyrics(to songID: UUID, lrcContent: String) {
        guard let idx = songs.firstIndex(where: { $0.id == songID }) else { return }
        songs[idx].lyricsText = lrcContent
        if currentSong?.id == songID {
            currentSong = songs[idx]
            parsedLyrics = Self.parseLRC(lrcContent)
        }
        saveSongs()
    }

    func play(song: SongItem, context: [SongItem]? = nil, useFadeIn: Bool = false) {
        if let ctx = context, !ctx.isEmpty {
            activeContextSongs = ctx
        } else if activeContextSongs.isEmpty {
            activeContextSongs = songs
        }

        guard let file = try? AVAudioFile(forReading: song.fileURL) else { return }
        playbackToken = UUID()
        isCrossfadingOut = false
        fadeTimer?.invalidate()
        playerNode.stop()
        engine.stop()

        setupAudioSession()
        engine.disconnectNodeOutput(playerNode)
        engine.disconnectNodeOutput(timePitchNode)
        engine.disconnectNodeOutput(eqNode)
        engine.connect(playerNode, to: timePitchNode, format: file.processingFormat)
        engine.connect(timePitchNode, to: eqNode, format: file.processingFormat)
        engine.connect(eqNode, to: engine.mainMixerNode, format: file.processingFormat)
        timePitchNode.rate = playbackRate

        audioFile = file
        sampleRate = file.processingFormat.sampleRate
        duration = Double(file.length) / sampleRate
        seekOffset = 0
        currentTime = 0
        hasScheduledCurrent = true
        currentSong = song
        parsedLyrics = Self.parseLRC(song.lyricsText ?? "")

        try? engine.start()

        let token = playbackToken
        playerNode.scheduleFile(file, at: nil) { [weak self] in
            DispatchQueue.main.async {
                guard let self = self, self.playbackToken == token else { return }
                self.handleTrackFinished()
            }
        }

        if useFadeIn && crossfadeSeconds > 0 {
            playerNode.volume = 0.05
            playerNode.play()
            runVolumeFade(to: 1.0, duration: min(crossfadeSeconds * 0.6, 2.0))
        } else {
            playerNode.volume = 1.0
            playerNode.play()
        }

        isPlaying = true
        startTimer()
        saveResumePosition()
        updateNowPlayingInfo()
    }

    private func runVolumeFade(to target: Float, duration: Double, completion: (() -> Void)? = nil) {
        fadeTimer?.invalidate()
        let startVol = playerNode.volume
        let steps = max(1, Int(duration / 0.05))
        var step = 0
        fadeTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] t in
            guard let self = self else { t.invalidate(); return }
            step += 1
            let progress = min(1.0, Float(step) / Float(steps))
            self.playerNode.volume = startVol + (target - startVol) * progress
            if step >= steps {
                t.invalidate()
                completion?()
            }
        }
    }

    func togglePlayPause() {
        guard let song = currentSong else {
            if let first = songs.first { play(song: first, context: songs) }
            return
        }
        if !hasScheduledCurrent {
            let resumeTime = currentTime
            play(song: song, context: activeContextSongs.isEmpty ? songs : activeContextSongs)
            if resumeTime > 1 && resumeTime < duration - 1 {
                seek(to: resumeTime)
            }
            return
        }
        if isPlaying {
            playerNode.pause()
            isPlaying = false
            stopTimer()
            saveResumePosition()
        } else {
            setupAudioSession()
            if !engine.isRunning { try? engine.start() }
            playerNode.volume = 1.0
            playerNode.play()
            isPlaying = true
            startTimer()
        }
        updateNowPlayingInfo()
    }

    func seek(to time: TimeInterval) {
        guard let file = audioFile, duration > 0 else { return }
        let clamped = max(0, min(time, duration))
        let startFrame = AVAudioFramePosition(clamped * sampleRate)
        let remaining = AVAudioFrameCount(max(0, file.length - startFrame))
        guard remaining > 0 else { return }

        let wasPlaying = isPlaying
        playbackToken = UUID()
        isCrossfadingOut = false
        fadeTimer?.invalidate()
        playerNode.stop()
        playerNode.volume = 1.0
        seekOffset = clamped
        currentTime = clamped
        hasScheduledCurrent = true

        let token = playbackToken
        playerNode.scheduleSegment(file, startingFrame: startFrame, frameCount: remaining, at: nil) { [weak self] in
            DispatchQueue.main.async {
                guard let self = self, self.playbackToken == token else { return }
                self.handleTrackFinished()
            }
        }
        if wasPlaying {
            if !engine.isRunning { try? engine.start() }
            playerNode.play()
            isPlaying = true
        }
        saveResumePosition()
        updateNowPlayingInfo()
    }

    func playNext(useFadeIn: Bool = false) {
        if !upNextQueue.isEmpty {
            let next = upNextQueue.removeFirst()
            play(song: next, useFadeIn: useFadeIn)
            return
        }
        let pool = activeContextSongs.isEmpty ? songs : activeContextSongs
        guard !pool.isEmpty else { return }
        if isShuffle, pool.count > 1 {
            let others = pool.filter { $0.id != currentSong?.id }
            if let pick = others.randomElement() { play(song: pick, useFadeIn: useFadeIn) }
            return
        }
        if let current = currentSong, let idx = pool.firstIndex(where: { $0.id == current.id }) {
            let nextIdx = (idx + 1) % pool.count
            play(song: pool[nextIdx], useFadeIn: useFadeIn)
        } else if let first = pool.first {
            play(song: first, useFadeIn: useFadeIn)
        }
    }

    func playPrevious() {
        let pool = activeContextSongs.isEmpty ? songs : activeContextSongs
        guard !pool.isEmpty else { return }
        if currentTime > 3 {
            seek(to: 0)
            return
        }
        if let current = currentSong, let idx = pool.firstIndex(where: { $0.id == current.id }) {
            let prevIdx = (idx - 1 + pool.count) % pool.count
            play(song: pool[prevIdx])
        }
    }

    func playNextUp(_ song: SongItem) {
        upNextQueue.removeAll { $0.id == song.id }
        upNextQueue.insert(song, at: 0)
    }

    func addToQueue(_ song: SongItem) {
        upNextQueue.append(song)
    }

    func moveQueue(fromOffsets: IndexSet, toOffset: Int) {
        upNextQueue.move(fromOffsets: fromOffsets, toOffset: toOffset)
    }

    func removeFromQueue(atOffsets: IndexSet) {
        upNextQueue.remove(atOffsets: atOffsets)
    }

    func queueNextPlaylist() {
        guard !playlists.isEmpty else { return }
        let firstList = playlists[0]
        let listSongs = songs.filter { firstList.songIDs.contains($0.id) }
        for s in listSongs where s.id != currentSong?.id {
            if !upNextQueue.contains(where: { $0.id == s.id }) {
                upNextQueue.append(s)
            }
        }
    }

    func setSleepTimer(minutes: Int?) {
        sleepTimer?.invalidate()
        sleepTimer = nil
        guard let mins = minutes, mins > 0 else {
            sleepRemainingSeconds = nil
            return
        }
        sleepRemainingSeconds = mins * 60
        sleepTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self = self, let rem = self.sleepRemainingSeconds else { return }
            if rem <= 1 {
                self.sleepTimer?.invalidate()
                self.sleepTimer = nil
                self.sleepRemainingSeconds = nil
                if self.isPlaying { self.togglePlayPause() }
            } else {
                self.sleepRemainingSeconds = rem - 1
            }
        }
    }

    func toggleFavorite(songID: UUID) {
        guard let idx = songs.firstIndex(where: { $0.id == songID }) else { return }
        songs[idx].isFavorite.toggle()
        if currentSong?.id == songID { currentSong = songs[idx] }
        saveSongs()
    }

    func createPlaylist(name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        playlists.append(PlaylistItem(id: UUID(), name: trimmed, songIDs: []))
        savePlaylists()
    }

    func deletePlaylists(at offsets: IndexSet) {
        playlists.remove(atOffsets: offsets)
        savePlaylists()
    }

    func addSong(_ songID: UUID, to playlistID: UUID) {
        guard let idx = playlists.firstIndex(where: { $0.id == playlistID }) else { return }
        if !playlists[idx].songIDs.contains(songID) {
            playlists[idx].songIDs.append(songID)
            savePlaylists()
        }
    }

    func removeSong(_ songID: UUID, from playlistID: UUID) {
        guard let idx = playlists.firstIndex(where: { $0.id == playlistID }) else { return }
        playlists[idx].songIDs.removeAll { $0 == songID }
        savePlaylists()
    }

    private func handleTrackFinished() {
        isCrossfadingOut = false
        if stopAfterCurrentTrack {
            stopAfterCurrentTrack = false
            isPlaying = false
            hasScheduledCurrent = false
            stopTimer()
            currentTime = 0
            saveResumePosition()
            updateNowPlayingInfo()
            return
        }
        if isRepeat, let current = currentSong {
            play(song: current, useFadeIn: crossfadeSeconds > 0)
        } else {
            playNext(useFadeIn: crossfadeSeconds > 0)
        }
    }

    private func startTimer() {
        stopTimer()
        var tickCount = 0
        timer = Timer.scheduledTimer(withTimeInterval: 0.3, repeats: true) { [weak self] _ in
            guard let self = self, self.isPlaying,
                  let nodeTime = self.playerNode.lastRenderTime,
                  let playerTime = self.playerNode.playerTime(forNodeTime: nodeTime) else { return }
            let elapsed = Double(playerTime.sampleTime) / playerTime.sampleRate
            self.currentTime = min(self.duration, self.seekOffset + elapsed)

            let remaining = self.duration - self.currentTime
            if self.crossfadeSeconds > 0 && !self.isCrossfadingOut && !self.stopAfterCurrentTrack && self.duration > (self.crossfadeSeconds * 2 + 2) && remaining <= self.crossfadeSeconds && remaining > 0.2 {
                self.isCrossfadingOut = true
                let fadeDur = max(0.3, remaining - 0.1)
                self.runVolumeFade(to: 0.05, duration: fadeDur) { [weak self] in
                    guard let self = self, self.isPlaying else { return }
                    self.handleTrackFinished()
                }
            }

            tickCount += 1
            if tickCount % 10 == 0 {
                self.saveResumePosition()
            }
        }
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    private func setupRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()

        center.playCommand.isEnabled = true
        center.playCommand.addTarget { [weak self] _ in
            if self?.isPlaying == false { self?.togglePlayPause() }
            return .success
        }

        center.pauseCommand.isEnabled = true
        center.pauseCommand.addTarget { [weak self] _ in
            if self?.isPlaying == true { self?.togglePlayPause() }
            return .success
        }

        center.nextTrackCommand.isEnabled = true
        center.nextTrackCommand.addTarget { [weak self] _ in
            self?.playNext()
            return .success
        }

        center.previousTrackCommand.isEnabled = true
        center.previousTrackCommand.addTarget { [weak self] _ in
            self?.playPrevious()
            return .success
        }

        center.changePlaybackPositionCommand.isEnabled = true
        center.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let posEvent = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            self?.seek(to: posEvent.positionTime)
            return .success
        }

        center.bookmarkCommand.isEnabled = true
        center.bookmarkCommand.localizedTitle = "Çalma Listesini Sıraya Ekle"
        center.bookmarkCommand.addTarget { [weak self] _ in
            self?.queueNextPlaylist()
            return .success
        }
    }

    private func updateNowPlayingInfo() {
        guard let song = currentSong else { return }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: song.title,
            MPMediaItemPropertyArtist: song.artist,
            MPMediaItemPropertyAlbumTitle: "Müzik Çalar • \(song.fileExtension)",
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: currentTime,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? Double(playbackRate) : 0.0,
            MPNowPlayingInfoPropertyDefaultPlaybackRate: Double(playbackRate)
        ]
        if let img = song.artworkImage ?? UIImage(named: "AppIcon60x60") {
            info[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: img.size) { _ in img }
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    static func parseLRC(_ text: String) -> [LyricLine] {
        var lines: [LyricLine] = []
        for raw in text.components(separatedBy: .newlines) {
            let trimmed = raw.trimmingCharacters(in: .whitespaces)
            guard trimmed.hasPrefix("["), let closeIdx = trimmed.firstIndex(of: "]") else { continue }
            let timeStr = String(trimmed[trimmed.index(after: trimmed.startIndex)..<closeIdx])
            let lyric = String(trimmed[trimmed.index(after: closeIdx)...]).trimmingCharacters(in: .whitespaces)
            let parts = timeStr.split(separator: ":")
            if parts.count == 2, let min = Double(parts[0]), let sec = Double(parts[1]) {
                lines.append(LyricLine(time: min * 60 + sec, text: lyric))
            }
        }
        return lines.sorted { $0.time < $1.time }
    }

    private func saveResumePosition() {
        if let id = currentSong?.id {
            UserDefaults.standard.set(id.uuidString, forKey: lastSongKey)
            UserDefaults.standard.set(currentTime, forKey: lastPosKey)
        }
    }

    private func saveSongs() {
        if let data = try? JSONEncoder().encode(songs) {
            UserDefaults.standard.set(data, forKey: songsKey)
        }
    }

    private func savePlaylists() {
        if let data = try? JSONEncoder().encode(playlists) {
            UserDefaults.standard.set(data, forKey: playlistsKey)
        }
    }

    private func saveEQ() {
        UserDefaults.standard.set(selectedPresetID, forKey: eqKey + ".id")
        UserDefaults.standard.set(eqGains, forKey: eqKey + ".gains")
    }

    private func loadSavedData() {
        if let data = UserDefaults.standard.data(forKey: songsKey),
           let decoded = try? JSONDecoder().decode([SongItem].self, from: data) {
            songs = decoded
        }
        if let data = UserDefaults.standard.data(forKey: playlistsKey),
           let decoded = try? JSONDecoder().decode([PlaylistItem].self, from: data) {
            playlists = decoded
        }
        if let id = UserDefaults.standard.string(forKey: eqKey + ".id") {
            selectedPresetID = id
        }
        if let gains = UserDefaults.standard.array(forKey: eqKey + ".gains") as? [Float], gains.count == 5 {
            eqGains = gains
            syncEQToEngine()
        }
        crossfadeSeconds = UserDefaults.standard.double(forKey: crossfadeKey)
        if let rawSort = UserDefaults.standard.string(forKey: sortKey),
           let savedSort = SongSortOrder(rawValue: rawSort) {
            sortOrder = savedSort
        }
        if let lastIDStr = UserDefaults.standard.string(forKey: lastSongKey),
           let lastID = UUID(uuidString: lastIDStr),
           let savedSong = songs.first(where: { $0.id == lastID }) {
            let savedPos = UserDefaults.standard.double(forKey: lastPosKey)
            currentSong = savedSong
            duration = savedSong.duration
            currentTime = min(savedPos, savedSong.duration)
            parsedLyrics = Self.parseLRC(savedSong.lyricsText ?? "")
            hasScheduledCurrent = false
        }
    }
}