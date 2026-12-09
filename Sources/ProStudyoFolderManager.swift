import Foundation
import AVFoundation

// MARK: - ProStudyoMod Folder Architecture & Dual Lyrics Export Engine
/// Manages iPhone'umda / ProStudyoMod/:
///   - Şarkılar/    (Original incoming songs)
///   - Düzenleme/   (Per-song dated workspace: <slug>-<ddMMyy>/ containing .mp3/.m4a + .txt + .lrc)
///   - Sözler/      (Original incoming lyrics .txt / .lrc)
///   - Beat/        (Original incoming beats)
final class ProStudyoFolderManager {
    static let shared = ProStudyoFolderManager()
    private init() {}

    var documentsURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    var rootFolderURL: URL {
        documentsURL.appendingPathComponent("ProStudyoMod", isDirectory: true)
    }

    var songsFolderURL: URL {
        rootFolderURL.appendingPathComponent("Şarkılar", isDirectory: true)
    }

    var editsFolderURL: URL {
        rootFolderURL.appendingPathComponent("Düzenleme", isDirectory: true)
    }

    var lyricsFolderURL: URL {
        rootFolderURL.appendingPathComponent("Sözler", isDirectory: true)
    }

    var beatsFolderURL: URL {
        rootFolderURL.appendingPathComponent("Beat", isDirectory: true)
    }

    func ensureFolderStructure() {
        let fm = FileManager.default
        for url in [rootFolderURL, songsFolderURL, editsFolderURL, lyricsFolderURL, beatsFolderURL] {
            if !fm.fileExists(atPath: url.path) {
                try? fm.createDirectory(at: url, withIntermediateDirectories: true)
            }
        }
    }

    func slugify(_ raw: String) -> String {
        let map: [Character: String] = [
            "ç": "c", "Ç": "c", "ğ": "g", "Ğ": "g", "ı": "i", "İ": "i",
            "ö": "o", "Ö": "o", "ş": "s", "Ş": "s", "ü": "u", "Ü": "u"
        ]
        var out = ""
        for ch in raw.lowercased() {
            if let rep = map[ch] {
                out.append(rep)
            } else if ch.isLetter || ch.isNumber {
                out.append(ch)
            }
        }
        return out.isEmpty ? "sarki" : String(out.prefix(32))
    }

    func todayStamp() -> String {
        let df = DateFormatter()
        df.dateFormat = "ddMMyy"
        return df.string(from: Date())
    }

    /// Lists external lyrics files (.txt, .lrc) stored in ProStudyoMod/Sözler/
    func availableExternalLyrics() -> [URL] {
        ensureFolderStructure()
        let items = (try? FileManager.default.contentsOfDirectory(at: lyricsFolderURL, includingPropertiesForKeys: nil)) ?? []
        return items.filter { ["txt", "lrc"].contains($0.pathExtension.lowercased()) }.sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    /// Lists original beats stored in ProStudyoMod/Beat/
    func availableBeats() -> [URL] {
        ensureFolderStructure()
        let exts = Set(["mp3", "m4a", "wav", "flac", "aac", "aiff"])
        let items = (try? FileManager.default.contentsOfDirectory(at: beatsFolderURL, includingPropertiesForKeys: nil)) ?? []
        return items.filter { exts.contains($0.pathExtension.lowercased()) }.sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    /// Saves or updates the single dated edit bundle under ProStudyoMod/Düzenleme/<slug>-<ddMMyy>/
    /// Keeps originals untouched, replaces prior dated folder for the same slug so only 1 clean set exists.
    /// Writes:
    ///  1. Audio with EMBEDDED lyrics (ID3v2.3 USLT for .mp3, or ©lyr for .m4a mixdown)
    ///  2. Matching <slug>-<ddMMyy>.txt
    ///  3. Matching <slug>-<ddMMyy>.lrc
    func saveEditedSongBundle(
        songTitle: String,
        sourceAudioURL: URL?,
        lyricsText: String,
        warnings: [String],
        voiceTakeURLs: [URL],
        completion: @escaping (Result<URL, Error>) -> Void
    ) {
        DispatchQueue.global(qos: .userInitiated).async {
            self.ensureFolderStructure()
            let fm = FileManager.default
            let slug = self.slugify(songTitle)
            let stamp = self.todayStamp()
            let baseName = "\(slug)-\(stamp)"
            let targetDir = self.editsFolderURL.appendingPathComponent(baseName, isDirectory: true)

            // Clean any older dated folder for the exact same song slug so only 1 updated bundle remains
            if let existingDirs = try? fm.contentsOfDirectory(at: self.editsFolderURL, includingPropertiesForKeys: nil) {
                for dir in existingDirs {
                    let name = dir.lastPathComponent
                    if name.hasPrefix("\(slug)-") && dir.path != targetDir.path {
                        try? fm.removeItem(at: dir)
                    }
                }
            }

            do {
                if !fm.fileExists(atPath: targetDir.path) {
                    try fm.createDirectory(at: targetDir, withIntermediateDirectories: true)
                }

                // 1. Write .txt (Plain Lyrics + Studio Warnings)
                let txtURL = targetDir.appendingPathComponent("\(baseName).txt")
                var fullTxt = "\(songTitle)\nTarih: \(stamp)\n\n\(lyricsText)"
                if !warnings.isEmpty {
                    fullTxt += "\n\n--- Stüdyo Uyarıları ---\n" + warnings.map { "• \($0)" }.joined(separator: "\n")
                }
                try fullTxt.write(to: txtURL, atomically: true, encoding: .utf8)

                // 2. Write .lrc (Timed Karaoke Lyrics for Samsung Music, Poweramp, VLC, Musicolet)
                let lrcURL = targetDir.appendingPathComponent("\(baseName).lrc")
                let lrcContent = self.buildLRCContent(title: songTitle, rawLyrics: lyricsText)
                try lrcContent.write(to: lrcURL, atomically: true, encoding: .utf8)

                // 3. Write Audio with Embedded Lyrics (ID3 USLT for MP3 or ©lyr for M4A)
                guard let srcAudio = sourceAudioURL, fm.fileExists(atPath: srcAudio.path) else {
                    DispatchQueue.main.async { completion(.success(targetDir)) }
                    return
                }

                let ext = srcAudio.pathExtension.lowercased()
                let hasVoiceTakes = !voiceTakeURLs.filter { fm.fileExists(atPath: $0.path) }.isEmpty

                if ext == "mp3" && !hasVoiceTakes {
                    // Keep as .mp3 and inject standard ID3v2.3 USLT embedded lyrics tag directly!
                    let outMP3 = targetDir.appendingPathComponent("\(baseName).mp3")
                    try self.writeMP3WithEmbeddedUSLT(sourceURL: srcAudio, destinationURL: outMP3, lyrics: lyricsText)
                    DispatchQueue.main.async { completion(.success(outMP3)) }
                } else {
                    // Mix beat + voice takes (if any) into high-quality M4A with embedded ©lyr metadata
                    let outM4A = targetDir.appendingPathComponent("\(baseName).m4a")
                    self.exportM4AWithEmbeddedLyrics(
                        sourceURL: srcAudio,
                        voiceTakeURLs: voiceTakeURLs,
                        destinationURL: outM4A,
                        title: songTitle,
                        lyrics: lyricsText
                    ) { result in
                        DispatchQueue.main.async { completion(result) }
                    }
                }
            } catch {
                DispatchQueue.main.async { completion(.failure(error)) }
            }
        }
    }

    func buildLRCContent(title: String, rawLyrics: String) -> String {
        var lines: [String] = ["[ti:\(title)]", "[by:Pro Stüdyo v2.0]"]
        var fallbackSec = 0
        for raw in rawLyrics.components(separatedBy: .newlines) {
            let trimmed = raw.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty else { continue }
            if trimmed.range(of: #"^\[\d{2}:\d{2}"#, options: .regularExpression) != nil {
                lines.append(trimmed)
            } else {
                let mm = fallbackSec / 60
                let ss = fallbackSec % 60
                lines.append(String(format: "[%02d:%02d.00]%@", mm, ss, trimmed))
                fallbackSec += 4
            }
        }
        return lines.joined(separator: "\n")
    }

    // MARK: - Pure Swift ID3v2.3 USLT (Unsynchronized Lyrics) Tag Injector for MP3
    /// Prepends/updates an ID3v2.3 header with a UTF-16 USLT frame (language "tur") without re-encoding MP3 audio.
    func writeMP3WithEmbeddedUSLT(sourceURL: URL, destinationURL: URL, lyrics: String) throws {
        let originalData = try Data(contentsOf: sourceURL)
        var audioPayload = originalData

        // Strip existing ID3v2 header if present so we write a clean updated ID3v2.3 header
        if originalData.count >= 10,
           originalData[0] == 0x49, originalData[1] == 0x44, originalData[2] == 0x33 { // "ID3"
            let size = (Int(originalData[6] & 0x7F) << 21)
                     | (Int(originalData[7] & 0x7F) << 14)
                     | (Int(originalData[8] & 0x7F) << 7)
                     | Int(originalData[9] & 0x7F)
            let headerEnd = min(originalData.count, 10 + size)
            audioPayload = originalData.subdata(in: headerEnd..<originalData.count)
        }

        // Build USLT frame body:
        // [0x01 UTF-16 w/ BOM] + "tur" + [0xFF, 0xFE, 0x00, 0x00 empty desc] + [UTF-16LE lyrics with BOM]
        var frameBody = Data()
        frameBody.append(0x01) // UTF-16 with BOM
        frameBody.append(contentsOf: "tur".utf8)
        frameBody.append(contentsOf: [0xFF, 0xFE, 0x00, 0x00]) // empty descriptor terminated in UTF-16
        frameBody.append(contentsOf: [0xFF, 0xFE]) // UTF-16LE BOM for lyrics text
        if let utf16 = lyrics.data(using: .utf16LittleEndian) {
            frameBody.append(utf16)
        }

        // ID3v2.3 Frame Header: "USLT" (4) + 32-bit big-endian size (4) + flags (2)
        var frame = Data()
        frame.append(contentsOf: "USLT".utf8)
        let fSize = UInt32(frameBody.count)
        frame.append(UInt8((fSize >> 24) & 0xFF))
        frame.append(UInt8((fSize >> 16) & 0xFF))
        frame.append(UInt8((fSize >> 8) & 0xFF))
        frame.append(UInt8(fSize & 0xFF))
        frame.append(contentsOf: [0x00, 0x00])
        frame.append(frameBody)

        // ID3v2.3 Header: "ID3" + version 3.0 + flags 0 + synchsafe 28-bit size
        let tagSize = frame.count
        var header = Data()
        header.append(contentsOf: [0x49, 0x44, 0x33, 0x03, 0x00, 0x00])
        header.append(UInt8((tagSize >> 21) & 0x7F))
        header.append(UInt8((tagSize >> 14) & 0x7F))
        header.append(UInt8((tagSize >> 7) & 0x7F))
        header.append(UInt8(tagSize & 0x7F))

        var outData = Data(capacity: header.count + frame.count + audioPayload.count)
        outData.append(header)
        outData.append(frame)
        outData.append(audioPayload)

        if FileManager.default.fileExists(atPath: destinationURL.path) {
            try FileManager.default.removeItem(at: destinationURL)
        }
        try outData.write(to: destinationURL, options: .atomic)
    }

    // MARK: - M4A Mixdown + Embedded ©lyr Lyrics via AVFoundation
    func exportM4AWithEmbeddedLyrics(
        sourceURL: URL,
        voiceTakeURLs: [URL],
        destinationURL: URL,
        title: String,
        lyrics: String,
        completion: @escaping (Result<URL, Error>) -> Void
    ) {
        let composition = AVMutableComposition()
        let baseAsset = AVURLAsset(url: sourceURL)

        guard let baseTrack = baseAsset.tracks(withMediaType: .audio).first,
              let compBaseTrack = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) else {
            completion(.failure(NSError(domain: "ProStudyo", code: 1, userInfo: [NSLocalizedDescriptionKey: "Ses kanalı okunamadı"])))
            return
        }

        do {
            try compBaseTrack.insertTimeRange(CMTimeRange(start: .zero, duration: baseAsset.duration), of: baseTrack, at: .zero)
            // Overlay recorded voice takes if present
            for takeURL in voiceTakeURLs where FileManager.default.fileExists(atPath: takeURL.path) {
                let takeAsset = AVURLAsset(url: takeURL)
                if let takeAudio = takeAsset.tracks(withMediaType: .audio).first,
                   let compTake = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) {
                    let dur = min(takeAsset.duration, baseAsset.duration)
                    try? compTake.insertTimeRange(CMTimeRange(start: .zero, duration: dur), of: takeAudio, at: .zero)
                }
            }
        } catch {
            completion(.failure(error))
            return
        }

        if FileManager.default.fileExists(atPath: destinationURL.path) {
            try? FileManager.default.removeItem(at: destinationURL)
        }

        guard let exporter = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetAppleM4A) else {
            completion(.failure(NSError(domain: "ProStudyo", code: 2, userInfo: [NSLocalizedDescriptionKey: "Dışa aktarma oturumu açılamadı"])))
            return
        }

        let titleItem = AVMutableMetadataItem()
        titleItem.identifier = .commonIdentifierTitle
        titleItem.value = title as NSString

        let lyricsItem = AVMutableMetadataItem()
        lyricsItem.identifier = .iTunesMetadataLyrics
        lyricsItem.value = lyrics as NSString

        exporter.outputURL = destinationURL
        exporter.outputFileType = .m4a
        exporter.metadata = [titleItem, lyricsItem]

        exporter.exportAsynchronously {
            switch exporter.status {
            case .completed:
                completion(.success(destinationURL))
            default:
                completion(.failure(exporter.error ?? NSError(domain: "ProStudyo", code: 3, userInfo: [NSLocalizedDescriptionKey: "Dışa aktarma başarısız"])))
            }
        }
    }
}
