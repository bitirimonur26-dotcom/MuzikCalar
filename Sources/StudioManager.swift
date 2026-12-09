import Foundation
import AVFoundation
import SwiftUI

// MARK: - Studio Models

struct VoiceTake: Identifiable, Codable, Equatable {
    let id: UUID
    var title: String
    let fileName: String
    var duration: TimeInterval
    var timestampInSong: TimeInterval?
    var createdAt: Date

    var fileURL: URL {
        StudioManager.takesDirectory.appendingPathComponent(fileName)
    }

    init(id: UUID = UUID(), title: String, fileName: String, duration: TimeInterval = 0, timestampInSong: TimeInterval? = nil, createdAt: Date = Date()) {
        self.id = id
        self.title = title
        self.fileName = fileName
        self.duration = duration
        self.timestampInSong = timestampInSong
        self.createdAt = createdAt
    }
}

struct NoteSnapshot: Identifiable, Codable, Equatable {
    let id: UUID
    var label: String
    var content: String
    var createdAt: Date

    init(id: UUID = UUID(), label: String, content: String, createdAt: Date = Date()) {
        self.id = id
        self.label = label
        self.content = content
        self.createdAt = createdAt
    }
}

struct StudioNote: Identifiable, Codable, Equatable {
    let id: UUID
    var title: String
    var content: String
    var bpm: Int?
    var musicalKey: String
    var linkedSongFileName: String?
    var linkedSongTitle: String?
    var takes: [VoiceTake]
    var snapshots: [NoteSnapshot]
    var updatedAt: Date
    var icon: String
    var colorHex: String
    var patternRaw: String
    var warnings: [String]

    init(
        id: UUID = UUID(),
        title: String = "Yeni Karalama",
        content: String = "",
        bpm: Int? = nil,
        musicalKey: String = "",
        linkedSongFileName: String? = nil,
        linkedSongTitle: String? = nil,
        takes: [VoiceTake] = [],
        snapshots: [NoteSnapshot] = [],
        updatedAt: Date = Date(),
        icon: String = "✍️",
        colorHex: String = "#FAAE3D",
        patternRaw: String = "Gradyan",
        warnings: [String] = []
    ) {
        self.id = id
        self.title = title
        self.content = content
        self.bpm = bpm
        self.musicalKey = musicalKey
        self.linkedSongFileName = linkedSongFileName
        self.linkedSongTitle = linkedSongTitle
        self.takes = takes
        self.snapshots = snapshots
        self.updatedAt = updatedAt
        self.icon = icon
        self.colorHex = colorHex
        self.patternRaw = patternRaw
        self.warnings = warnings
    }

    enum CodingKeys: String, CodingKey {
        case id, title, content, bpm, musicalKey, linkedSongFileName, linkedSongTitle, takes, snapshots, updatedAt, icon, colorHex, patternRaw, warnings
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? "Yeni Karalama"
        content = try c.decodeIfPresent(String.self, forKey: .content) ?? ""
        bpm = try c.decodeIfPresent(Int.self, forKey: .bpm)
        musicalKey = try c.decodeIfPresent(String.self, forKey: .musicalKey) ?? ""
        linkedSongFileName = try c.decodeIfPresent(String.self, forKey: .linkedSongFileName)
        linkedSongTitle = try c.decodeIfPresent(String.self, forKey: .linkedSongTitle)
        takes = try c.decodeIfPresent([VoiceTake].self, forKey: .takes) ?? []
        snapshots = try c.decodeIfPresent([NoteSnapshot].self, forKey: .snapshots) ?? []
        updatedAt = try c.decodeIfPresent(Date.self, forKey: .updatedAt) ?? Date()
        icon = try c.decodeIfPresent(String.self, forKey: .icon) ?? "✍️"
        colorHex = try c.decodeIfPresent(String.self, forKey: .colorHex) ?? "#FAAE3D"
        patternRaw = try c.decodeIfPresent(String.self, forKey: .patternRaw) ?? "Gradyan"
        warnings = try c.decodeIfPresent([String].self, forKey: .warnings) ?? []
    }
}

// MARK: - StudioManager

final class StudioManager: NSObject, ObservableObject, AVAudioRecorderDelegate, AVAudioPlayerDelegate {
    static let studioDirectory: URL = {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = docs.appendingPathComponent("StudioData", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }()

    static let takesDirectory: URL = {
        let dir = studioDirectory.appendingPathComponent("Takes", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }()

    static let notesFileURL: URL = {
        studioDirectory.appendingPathComponent("studio_notes.json")
    }()

    @Published var notes: [StudioNote] = []
    @Published var isRecording: Bool = false
    @Published var recordingDuration: TimeInterval = 0
    @Published var playingTakeId: UUID? = nil
    @Published var studioStatus: String? = nil

    private var audioRecorder: AVAudioRecorder?
    private var takePlayer: AVAudioPlayer?
    private var recordingTimer: Timer?
    private var activeRecordingFileName: String?
    private var activeRecordingNoteId: UUID?
    private var activeRecordingTimestamp: TimeInterval?

    // Tap Tempo
    private var tapDates: [Date] = []

    override init() {
        super.init()
        loadNotes()
    }

    // MARK: Persistence

    func loadNotes() {
        guard let data = try? Data(contentsOf: Self.notesFileURL),
              let decoded = try? JSONDecoder().decode([StudioNote].self, from: data) else {
            notes = []
            return
        }
        notes = decoded.sorted { $0.updatedAt > $1.updatedAt }
    }

    func saveNotes() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted]
        if let data = try? encoder.encode(notes) {
            try? data.write(to: Self.notesFileURL, options: .atomic)
        }
    }

    // MARK: CRUD

    @discardableResult
    func createNote(title: String = "Yeni Karalama", linkedSong: Song? = nil) -> StudioNote {
        let note = StudioNote(
            title: linkedSong?.title ?? title,
            content: "",
            linkedSongFileName: linkedSong?.fileName,
            linkedSongTitle: linkedSong?.title
        )
        notes.insert(note, at: 0)
        saveNotes()
        return note
    }

    func findOrCreateNote(for song: Song) -> StudioNote {
        if let existing = notes.first(where: { $0.linkedSongFileName == song.fileName }) {
            return existing
        }
        return createNote(title: song.title, linkedSong: song)
    }

    func updateNote(_ note: StudioNote) {
        var updated = note
        updated.updatedAt = Date()
        if let idx = notes.firstIndex(where: { $0.id == note.id }) {
            notes[idx] = updated
        } else {
            notes.insert(updated, at: 0)
        }
        saveNotes()
    }


    func updateNoteAppearance(noteId: UUID, title: String, icon: String, colorHex: String, patternRaw: String) {
        guard let idx = notes.firstIndex(where: { $0.id == noteId }) else { return }
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { notes[idx].title = trimmed }
        notes[idx].icon = icon
        notes[idx].colorHex = colorHex
        notes[idx].patternRaw = patternRaw
        notes[idx].updatedAt = Date()
        saveNotes()
        showStatus("Not görünümü güncellendi")
    }

    func addWarning(_ text: String, to noteId: UUID) {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty, let idx = notes.firstIndex(where: { $0.id == noteId }) else { return }
        notes[idx].warnings.append(clean)
        notes[idx].updatedAt = Date()
        saveNotes()
    }

    func deleteNote(_ note: StudioNote) {
        for take in note.takes {
            try? FileManager.default.removeItem(at: take.fileURL)
        }
        notes.removeAll { $0.id == note.id }
        saveNotes()
    }

    // MARK: Quick Capture from Player (Tek Tuşla Anlık Not & Ses Kaydı)

    func appendQuickText(for song: Song?, at time: TimeInterval, tag: String?, text: String) {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }

        var note: StudioNote
        if let song = song {
            note = findOrCreateNote(for: song)
        } else {
            note = notes.first ?? createNote(title: "Hızlı Fikirler")
        }

        let stamp = AudioEngine.formatLRCTime(time)
        let prefix = (tag != nil && !(tag ?? "").isEmpty) ? "\(tag!) " : ""
        let line = "\(stamp) \(prefix)\(clean)"

        if note.content.isEmpty {
            note.content = line
        } else {
            note.content += "\n" + line
        }
        updateNote(note)
        showStatus("Not \(stamp) olarak kaydedildi")
    }

    // MARK: Snapshots (Sürüm Yedeği)

    func saveSnapshot(for noteId: UUID) {
        guard let idx = notes.firstIndex(where: { $0.id == noteId }) else { return }
        let count = notes[idx].snapshots.count + 1
        let snap = NoteSnapshot(
            label: "Taslak #\(count)",
            content: notes[idx].content
        )
        notes[idx].snapshots.insert(snap, at: 0)
        notes[idx].updatedAt = Date()
        saveNotes()
        showStatus("Taslak #\(count) yedeklendi")
    }

    func restoreSnapshot(_ snapshot: NoteSnapshot, for noteId: UUID) {
        guard let idx = notes.firstIndex(where: { $0.id == noteId }) else { return }
        notes[idx].content = snapshot.content
        notes[idx].updatedAt = Date()
        saveNotes()
        showStatus("\(snapshot.label) geri yüklendi")
    }

    // MARK: Voice Take Recording (Beat Çalarken Kayıt Destekli)

    func startRecording(for noteId: UUID, songTimestamp: TimeInterval?, audioEngine: AudioEngine) {
        guard !isRecording else { return }
        stopTakePlayback()

        AVAudioSession.sharedInstance().requestRecordPermission { [weak self] granted in
            DispatchQueue.main.async {
                guard let self = self else { return }
                guard granted else {
                    self.showStatus("Ayarlar'dan Mikrofon izni verin")
                    return
                }
                self.beginRecordingSession(noteId: noteId, songTimestamp: songTimestamp, audioEngine: audioEngine)
            }
        }
    }

    private func beginRecordingSession(noteId: UUID, songTimestamp: TimeInterval?, audioEngine: AudioEngine) {
        let wasPlaying = audioEngine.isPlaying
        let resumePos = audioEngine.currentTime

        // Beat çalmaya devam edebilsin diye .playAndRecord moduna geç
        audioEngine.configureAudioSession(forRecording: true)
        if wasPlaying {
            audioEngine.seek(to: resumePos)
        }

        let fileName = "Take_\(Int(Date().timeIntervalSince1970)).m4a"
        let fileURL = Self.takesDirectory.appendingPathComponent(fileName)

        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
            AVSampleRateKey: 44100.0,
            AVNumberOfChannelsKey: 1,
            AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue,
            AVEncoderBitRateKey: 128000
        ]

        do {
            let recorder = try AVAudioRecorder(url: fileURL, settings: settings)
            recorder.delegate = self
            recorder.prepareToRecord()
            recorder.record()

            self.audioRecorder = recorder
            self.activeRecordingFileName = fileName
            self.activeRecordingNoteId = noteId
            self.activeRecordingTimestamp = songTimestamp
            self.isRecording = true
            self.recordingDuration = 0

            self.recordingTimer?.invalidate()
            self.recordingTimer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
                guard let self = self, let rec = self.audioRecorder, rec.isRecording else { return }
                self.recordingDuration = rec.currentTime
            }
        } catch {
            showStatus("Kayıt başlatılamadı: \(error.localizedDescription)")
            audioEngine.configureAudioSession(forRecording: false)
        }
    }

    func stopRecording(audioEngine: AudioEngine) {
        guard isRecording, let recorder = audioRecorder else { return }
        let finalDuration = recorder.currentTime
        recorder.stop()
        recordingTimer?.invalidate()
        recordingTimer = nil
        isRecording = false

        if let noteId = activeRecordingNoteId,
           let fileName = activeRecordingFileName,
           let idx = notes.firstIndex(where: { $0.id == noteId }) {
            let takeNum = notes[idx].takes.count + 1
            let stampLabel = activeRecordingTimestamp != nil ? " (\(AudioEngine.formatTime(activeRecordingTimestamp!)))" : ""
            let take = VoiceTake(
                title: "Take \(takeNum)\(stampLabel)",
                fileName: fileName,
                duration: max(0.5, finalDuration),
                timestampInSong: activeRecordingTimestamp
            )
            notes[idx].takes.insert(take, at: 0)
            notes[idx].updatedAt = Date()
            saveNotes()
            showStatus("\(take.title) kaydedildi")
        }

        audioRecorder = nil
        activeRecordingFileName = nil
        activeRecordingNoteId = nil
        activeRecordingTimestamp = nil

        // Oynatma ses oturumuna temiz dönüş
        let wasPlaying = audioEngine.isPlaying
        let pos = audioEngine.currentTime
        audioEngine.configureAudioSession(forRecording: false)
        if wasPlaying {
            audioEngine.seek(to: pos)
        }
    }

    // MARK: Take Playback

    func togglePlayTake(_ take: VoiceTake, audioEngine: AudioEngine) {
        if playingTakeId == take.id {
            stopTakePlayback()
            return
        }
        stopTakePlayback()

        if audioEngine.isPlaying {
            audioEngine.pause()
        }

        do {
            let player = try AVAudioPlayer(contentsOf: take.fileURL)
            player.delegate = self
            player.prepareToPlay()
            player.play()
            takePlayer = player
            playingTakeId = take.id
        } catch {
            showStatus("Ses taslağı açılamadı")
        }
    }

    func stopTakePlayback() {
        takePlayer?.stop()
        takePlayer = nil
        playingTakeId = nil
    }

    func deleteTake(_ take: VoiceTake, from noteId: UUID) {
        if playingTakeId == take.id {
            stopTakePlayback()
        }
        try? FileManager.default.removeItem(at: take.fileURL)
        if let idx = notes.firstIndex(where: { $0.id == noteId }) {
            notes[idx].takes.removeAll { $0.id == take.id }
            notes[idx].updatedAt = Date()
            saveNotes()
        }
    }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        DispatchQueue.main.async {
            self.playingTakeId = nil
        }
    }

    // MARK: Turkish Syllable Counter & Rhyme Helper

    static func turkishSyllableCount(for line: String) -> Int {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return 0 }
        // [01:24] gibi zaman damgalarını ve [Verse] etiketlerini heceden hariç tut
        let cleaned = trimmed.replacingOccurrences(of: #"\[[^\]]+\]"#, with: "", options: .regularExpression)
        let vowels: Set<Character> = ["a", "e", "ı", "i", "o", "ö", "u", "ü", "A", "E", "I", "İ", "O", "Ö", "U", "Ü", "â", "î", "û", "Â", "Î", "Û"]
        return cleaned.reduce(0) { $0 + (vowels.contains($1) ? 1 : 0) }
    }

    static func rhymeEnding(for line: String) -> String? {
        let cleaned = line
            .replacingOccurrences(of: #"\[[^\]]+\]"#, with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard let lastWord = cleaned.split(whereSeparator: { !$0.isLetter }).last else { return nil }
        let lower = String(lastWord).lowercased(with: Locale(identifier: "tr_TR"))
        guard lower.count >= 2 else { return nil }
        return String(lower.suffix(min(3, lower.count)))
    }

    // MARK: Tap Tempo

    func registerTempoTap() -> Int? {
        let now = Date()
        if let last = tapDates.last, now.timeIntervalSince(last) > 2.5 {
            tapDates.removeAll()
        }
        tapDates.append(now)
        if tapDates.count > 8 {
            tapDates.removeFirst()
        }
        guard tapDates.count >= 2 else { return nil }
        var intervals: [TimeInterval] = []
        for i in 1..<tapDates.count {
            intervals.append(tapDates[i].timeIntervalSince(tapDates[i - 1]))
        }
        let avg = intervals.reduce(0, +) / Double(intervals.count)
        guard avg > 0.15 else { return nil }
        return Int(round(60.0 / avg))
    }

    // MARK: Export (.lrc & .txt)

    func exportNoteAsLRC(_ note: StudioNote, audioEngine: AudioEngine) {
        let baseName: String
        if let linked = note.linkedSongFileName {
            baseName = URL(fileURLWithPath: linked).deletingPathExtension().lastPathComponent
        } else {
            baseName = note.title.replacingOccurrences(of: "/", with: "-")
        }
        let lrcURL = AudioEngine.musicDirectory.appendingPathComponent("\(baseName).lrc")
        do {
            try note.content.write(to: lrcURL, atomically: true, encoding: .utf8)
            if let current = audioEngine.currentSong {
                audioEngine.loadLyrics(for: current)
            }
            showStatus("\(baseName).lrc oynatıcıya kaydedildi")
        } catch {
            showStatus(".lrc kaydedilemedi")
        }
    }

    func exportNoteAsTXTFile(_ note: StudioNote) -> URL? {
        var header = "# \(note.title)\n"
        if let bpm = note.bpm { header += "BPM: \(bpm)  " }
        if !note.musicalKey.isEmpty { header += "Ton: \(note.musicalKey)" }
        header += "\n\n\(note.content)\n"

        let safeTitle = note.title.replacingOccurrences(of: "/", with: "-")
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(safeTitle).txt")
        do {
            try header.write(to: url, atomically: true, encoding: .utf8)
            return url
        } catch {
            return nil
        }
    }

    func showStatus(_ msg: String) {
        DispatchQueue.main.async {
            self.studioStatus = msg
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) {
                if self.studioStatus == msg {
                    self.studioStatus = nil
                }
            }
        }
    }
}
