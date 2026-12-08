import Foundation
import AVFoundation
import MediaPlayer
import SwiftUI

struct SongItem: Identifiable, Codable, Equatable {
    let id: UUID
    var title: String
    var artist: String
    var fileName: String
    var fileExtension: String
    var duration: TimeInterval
    var isFavorite: Bool
    var lyricsText: String?

    var fileURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("MusicFiles")
            .appendingPathComponent(fileName)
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
    let gains: [Float] // 60Hz, 230Hz, 910Hz, 4kHz, 14kHz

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
    @Published var currentSong: SongItem?
    @Published var isPlaying = false
    @Published var currentTime: TimeInterval = 0
    @Published var duration: TimeInterval = 0
    @Published var isShuffle = false
    @Published var isRepeat = false
    @Published var selectedPresetID: String = "flat"
    @Published var eqGains: [Float] = [0, 0, 0, 0, 0]
    @Published var parsedLyrics: [LyricLine] = []

    private let engine = AVAudioEngine()
    private let playerNode = AVAudioPlayerNode()
    private let eqNode = AVAudioUnitEQ(numberOfBands: 5)
    private var audioFile: AVAudioFile?
    private var sampleRate: Double = 44100
    private var seekOffset: TimeInterval = 0
    private var playbackToken = UUID()
    private var timer: Timer?

    private let songsKey = "muzikcalar.songs.v1"
    private let playlistsKey = "muzikcalar.playlists.v1"
    private let eqKey = "muzikcalar.eq.v1"

    init() {
        setupAudioSession()
        setupEngine()
        setupRemoteCommands()
        loadSavedData()
    }

    private func setupAudioSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default)
        try? session.setActive(true)
    }

    private func setupEngine() {
        engine.attach(playerNode)
        engine.attach(eqNode)

        for i in 0..<5 {
            let band = eqNode.bands[i]
            band.filterType = .parametric
            band.frequency = EQPreset.frequencies[i]
            band.bandwidth = 1.0
            band.gain = eqGains[i]
            band.bypass = false
        }

        engine.connect(playerNode, to: eqNode, format: nil)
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

            if songs.contains(where: { $0.fileName == fileName }) { continue }

            var trackDuration: TimeInterval = 0
            if let file = try? AVAudioFile(forReading: destURL) {
                trackDuration = Double(file.length) / file.processingFormat.sampleRate
            }

            let rawTitle = url.deletingPathExtension().lastPathComponent
            let ext = url.pathExtension.uppercased()
            let newSong = SongItem(
                id: UUID(),
                title: rawTitle,
                artist: "Yerel Dosya",
                fileName: fileName,
                fileExtension: ext.isEmpty ? "SES" : ext,
                duration: trackDuration,
                isFavorite: false,
                lyricsText: nil
            )
            songs.append(newSong)
        }
        saveSongs()
    }

    func deleteSong(songID: UUID) {
        guard let idx = songs.firstIndex(where: { $0.id == songID }) else { return }
        let removed = songs[idx]

        if currentSong?.id == songID {
            playbackToken = UUID()
            playerNode.stop()
            stopTimer()
            isPlaying = false
            currentSong = nil
            currentTime = 0
            duration = 0
            audioFile = nil
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        }

        try? FileManager.default.removeItem(at: removed.fileURL)
        songs.remove(at: idx)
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

    func play(song: SongItem) {
        guard let file = try? AVAudioFile(forReading: song.fileURL) else { return }
        playbackToken = UUID()
        playerNode.stop()
        engine.stop()

        // Farklı örnekleme hızı (MP3 44.1kHz vs FLAC 48/96kHz) geçişlerinde ses bozulmasını önler
        engine.disconnectNodeOutput(playerNode)
        engine.disconnectNodeOutput(eqNode)
        engine.connect(playerNode, to: eqNode, format: file.processingFormat)
        engine.connect(eqNode, to: engine.mainMixerNode, format: file.processingFormat)

        audioFile = file
        sampleRate = file.processingFormat.sampleRate
        duration = Double(file.length) / sampleRate
        seekOffset = 0
        currentTime = 0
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
        playerNode.play()
        isPlaying = true
        startTimer()
        updateNowPlayingInfo()
    }

    func togglePlayPause() {
        guard currentSong != nil else {
            if let first = songs.first { play(song: first) }
            return
        }
        if isPlaying {
            playerNode.pause()
            isPlaying = false
            stopTimer()
        } else {
            if !engine.isRunning { try? engine.start() }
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
        playerNode.stop()
        seekOffset = clamped
        currentTime = clamped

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
        updateNowPlayingInfo()
    }

    func playNext() {
        guard !songs.isEmpty else { return }
        if isShuffle, songs.count > 1 {
            let others = songs.filter { $0.id != currentSong?.id }
            if let pick = others.randomElement() { play(song: pick) }
            return
        }
        if let current = currentSong, let idx = songs.firstIndex(where: { $0.id == current.id }) {
            let nextIdx = (idx + 1) % songs.count
            play(song: songs[nextIdx])
        } else if let first = songs.first {
            play(song: first)
        }
    }

    func playPrevious() {
        guard !songs.isEmpty else { return }
        if currentTime > 3 {
            seek(to: 0)
            return
        }
        if let current = currentSong, let idx = songs.firstIndex(where: { $0.id == current.id }) {
            let prevIdx = (idx - 1 + songs.count) % songs.count
            play(song: songs[prevIdx])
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
        if isRepeat, let current = currentSong {
            play(song: current)
        } else {
            playNext()
        }
    }

    private func startTimer() {
        stopTimer()
        timer = Timer.scheduledTimer(withTimeInterval: 0.4, repeats: true) { [weak self] _ in
            guard let self = self, self.isPlaying,
                  let nodeTime = self.playerNode.lastRenderTime,
                  let playerTime = self.playerNode.playerTime(forNodeTime: nodeTime) else { return }
            let elapsed = Double(playerTime.sampleTime) / playerTime.sampleRate
            self.currentTime = min(self.duration, self.seekOffset + elapsed)
        }
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    private func setupRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.addTarget { [weak self] _ in
            if self?.isPlaying == false { self?.togglePlayPause() }
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            if self?.isPlaying == true { self?.togglePlayPause() }
            return .success
        }
        center.nextTrackCommand.addTarget { [weak self] _ in
            self?.playNext()
            return .success
        }
        center.previousTrackCommand.addTarget { [weak self] _ in
            self?.playPrevious()
            return .success
        }
    }

    private func updateNowPlayingInfo() {
        guard let song = currentSong else { return }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = [
            MPMediaItemPropertyTitle: song.title,
            MPMediaItemPropertyArtist: song.artist,
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: currentTime,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0
        ]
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
    }
}