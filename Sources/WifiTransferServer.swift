import Foundation
import Network
import Combine

final class WifiTransferServer: ObservableObject {
    @Published var isRunning: Bool = false
    @Published var serverURL: String = ""
    @Published var lastLog: String = "Sunucu kapalı"

    private var listener: NWListener?
    private let port: NWEndpoint.Port = 8080
    private let queue = DispatchQueue(label: "com.kisisel.prostudyo.wifi", qos: .userInitiated)
    private weak var audioEngine: AudioEngine?
    private weak var studioManager: StudioManager?

    func start(audioEngine: AudioEngine, studioManager: StudioManager) {
        self.audioEngine = audioEngine
        self.studioManager = studioManager
        stop()

        do {
            let params = NWParameters.tcp
            params.allowLocalEndpointReuse = true
            let newListener = try NWListener(using: params, on: port)

            newListener.stateUpdateHandler = { [weak self] state in
                DispatchQueue.main.async {
                    guard let self = self else { return }
                    switch state {
                    case .ready:
                        let ip = Self.getWiFiAddress() ?? "127.0.0.1"
                        self.serverURL = "http://\(ip):\(self.port.rawValue)"
                        self.isRunning = true
                        self.lastLog = "Hazır: \(self.serverURL)"
                    case .failed(let err):
                        self.isRunning = false
                        self.lastLog = "Hata: \(err.localizedDescription)"
                    case .cancelled:
                        self.isRunning = false
                        self.lastLog = "Sunucu durduruldu"
                    default:
                        break
                    }
                }
            }

            newListener.newConnectionHandler = { [weak self] connection in
                self?.handleConnection(connection)
            }

            newListener.start(queue: queue)
            self.listener = newListener
        } catch {
            DispatchQueue.main.async {
                self.lastLog = "Başlatılamadı: \(error.localizedDescription)"
            }
        }
    }

    func stop() {
        listener?.cancel()
        listener = nil
        DispatchQueue.main.async {
            self.isRunning = false
            self.serverURL = ""
            self.lastLog = "Sunucu kapalı"
        }
    }

    // MARK: HTTP Connection Handling

    private func handleConnection(_ connection: NWConnection) {
        connection.start(queue: queue)
        receiveRequest(connection: connection, buffer: Data(), headerEndIndex: nil, contentLength: nil)
    }

    private func receiveRequest(connection: NWConnection, buffer: Data, headerEndIndex: Int?, contentLength: Int?) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 131072) { [weak self] data, _, isComplete, error in
            guard let self = self else { return }
            if error != nil {
                connection.cancel()
                return
            }

            var currentBuffer = buffer
            if let chunk = data {
                currentBuffer.append(chunk)
            }

            var hEnd = headerEndIndex
            var expectedLen = contentLength

            if hEnd == nil {
                let separator = Data("\r\n\r\n".utf8)
                if let range = currentBuffer.range(of: separator) {
                    hEnd = range.upperBound
                    let headerData = currentBuffer.subdata(in: 0..<range.lowerBound)
                    if let headerText = String(data: headerData, encoding: .utf8) {
                        expectedLen = self.parseContentLength(from: headerText)
                    } else {
                        expectedLen = 0
                    }
                }
            }

            if let bodyStart = hEnd {
                let currentBodySize = currentBuffer.count - bodyStart
                let targetLen = expectedLen ?? 0
                if currentBodySize >= targetLen || isComplete {
                    let headerData = currentBuffer.subdata(in: 0..<bodyStart)
                    let bodyData = currentBuffer.subdata(in: bodyStart..<min(bodyStart + targetLen, currentBuffer.count))
                    self.routeRequest(connection: connection, headerData: headerData, body: bodyData)
                    return
                }
            } else if isComplete {
                connection.cancel()
                return
            }

            self.receiveRequest(connection: connection, buffer: currentBuffer, headerEndIndex: hEnd, contentLength: expectedLen)
        }
    }

    private func parseContentLength(from header: String) -> Int {
        for line in header.components(separatedBy: "\r\n") {
            let lower = line.lowercased()
            if lower.hasPrefix("content-length:") {
                let val = line.dropFirst("content-length:".count).trimmingCharacters(in: .whitespaces)
                return Int(val) ?? 0
            }
        }
        return 0
    }

    private func routeRequest(connection: NWConnection, headerData: Data, body: Data) {
        guard let headerStr = String(data: headerData, encoding: .utf8),
              let firstLine = headerStr.components(separatedBy: "\r\n").first else {
            sendResponse(connection: connection, status: "400 Bad Request", contentType: "text/plain", body: Data("Bad Request".utf8))
            return
        }

        let parts = firstLine.components(separatedBy: " ")
        guard parts.count >= 2 else {
            sendResponse(connection: connection, status: "400 Bad Request", contentType: "text/plain", body: Data("Bad Request".utf8))
            return
        }

        let method = parts[0]
        let fullPath = parts[1]
        let pathOnly = fullPath.components(separatedBy: "?").first ?? fullPath

        if method == "GET" && pathOnly == "/" {
            sendResponse(connection: connection, status: "200 OK", contentType: "text/html; charset=utf-8", body: Data(Self.webPageHTML.utf8))
        } else if method == "GET" && pathOnly == "/songs" {
            let json = buildSongsJSON()
            sendResponse(connection: connection, status: "200 OK", contentType: "application/json; charset=utf-8", body: json)
        } else if method == "GET" && pathOnly == "/studio" {
            let json = buildStudioJSON()
            sendResponse(connection: connection, status: "200 OK", contentType: "application/json; charset=utf-8", body: json)
        } else if method == "GET" && pathOnly.hasPrefix("/download/") {
            let encoded = String(pathOnly.dropFirst("/download/".count))
            let fileName = (encoded.removingPercentEncoding ?? encoded).replacingOccurrences(of: "/", with: "")
            let fileURL = AudioEngine.musicDirectory.appendingPathComponent(fileName)
            sendRawFile(connection: connection, fileURL: fileURL, downloadName: fileName)
        } else if method == "GET" && pathOnly.hasPrefix("/download-take/") {
            let encoded = String(pathOnly.dropFirst("/download-take/".count))
            let fileName = (encoded.removingPercentEncoding ?? encoded).replacingOccurrences(of: "/", with: "")
            let fileURL = StudioManager.takesDirectory.appendingPathComponent(fileName)
            sendRawFile(connection: connection, fileURL: fileURL, downloadName: fileName)
        } else if method == "GET" && pathOnly.hasPrefix("/download-note/") {
            let idStr = String(pathOnly.dropFirst("/download-note/".count))
            sendStudioNoteTxt(connection: connection, idStr: idStr)
        } else if method == "POST" && pathOnly == "/upload" {
            handleRawUpload(connection: connection, fullPath: fullPath, body: body)
        } else {
            sendResponse(connection: connection, status: "404 Not Found", contentType: "text/plain", body: Data("Bulunamadi".utf8))
        }
    }

    // MARK: Endpoints

    private func handleRawUpload(connection: NWConnection, fullPath: String, body: Data) {
        var rawName = "Muzik_\(Int(Date().timeIntervalSince1970)).mp3"
        if let queryPart = fullPath.components(separatedBy: "?").dropFirst().first {
            for param in queryPart.components(separatedBy: "&") {
                let kv = param.components(separatedBy: "=")
                if kv.count == 2 && kv[0] == "name" {
                    let decoded = kv[1].removingPercentEncoding ?? kv[1]
                    let clean = URL(fileURLWithPath: decoded).lastPathComponent
                    if !clean.isEmpty { rawName = clean }
                }
            }
        }

        let destURL = AudioEngine.musicDirectory.appendingPathComponent(rawName)
        do {
            try body.write(to: destURL, options: .atomic)
            DispatchQueue.main.async {
                self.lastLog = "Alındı (Kayıpsız): \(rawName)"
                self.audioEngine?.refreshLibrary()
            }
            sendResponse(connection: connection, status: "200 OK", contentType: "application/json", body: Data("{\"ok\":true}".utf8))
        } catch {
            sendResponse(connection: connection, status: "500 Internal Server Error", contentType: "application/json", body: Data("{\"ok\":false}".utf8))
        }
    }

    private func buildSongsJSON() -> Data {
        struct SongItem: Codable {
            let fileName: String
            let title: String
            let sizeMB: String
            let ext: String
        }
        let fm = FileManager.default
        let files = (try? fm.contentsOfDirectory(at: AudioEngine.musicDirectory, includingPropertiesForKeys: [.fileSizeKey], options: [.skipsHiddenFiles])) ?? []
        let allowed: Set<String> = ["mp3", "flac", "wav", "m4a", "aac", "aiff", "caf", "lrc"]

        let items: [SongItem] = files.compactMap { url in
            let ext = url.pathExtension.lowercased()
            guard allowed.contains(ext) else { return nil }
            let sizeBytes = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            let mb = String(format: "%.1f MB", Double(sizeBytes) / 1_048_576.0)
            return SongItem(
                fileName: url.lastPathComponent,
                title: url.deletingPathExtension().lastPathComponent,
                sizeMB: mb,
                ext: ext.uppercased()
            )
        }.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }

        return (try? JSONEncoder().encode(items)) ?? Data("[]".utf8)
    }

    private func buildStudioJSON() -> Data {
        struct TakeDTO: Codable {
            let title: String
            let fileName: String
            let duration: String
        }
        struct NoteDTO: Codable {
            let id: String
            let title: String
            let meta: String
            let takes: [TakeDTO]
        }

        var notesCopy: [StudioNote] = []
        DispatchQueue.main.sync {
            notesCopy = self.studioManager?.notes ?? []
        }

        let dtos = notesCopy.map { note -> NoteDTO in
            var parts: [String] = []
            if let bpm = note.bpm { parts.append("\(bpm) BPM") }
            if !note.musicalKey.isEmpty { parts.append(note.musicalKey) }
            if let beat = note.linkedSongTitle { parts.append(beat) }
            let takes = note.takes.map { t in
                TakeDTO(title: t.title, fileName: t.fileName, duration: AudioEngine.formatTime(t.duration))
            }
            return NoteDTO(id: note.id.uuidString, title: note.title, meta: parts.joined(separator: " · "), takes: takes)
        }

        return (try? JSONEncoder().encode(dtos)) ?? Data("[]".utf8)
    }

    private func sendStudioNoteTxt(connection: NWConnection, idStr: String) {
        var found: StudioNote?
        DispatchQueue.main.sync {
            found = self.studioManager?.notes.first { $0.id.uuidString == idStr }
        }
        guard let note = found else {
            sendResponse(connection: connection, status: "404 Not Found", contentType: "text/plain", body: Data("Not bulunamadi".utf8))
            return
        }
        var text = "# \(note.title)\n"
        if let bpm = note.bpm { text += "BPM: \(bpm)  " }
        if !note.musicalKey.isEmpty { text += "Ton: \(note.musicalKey)" }
        text += "\n\n\(note.content)\n"
        let safeName = note.title.replacingOccurrences(of: "\"", with: "") + ".txt"
        let headers = "HTTP/1.1 200 OK\r\nContent-Type: text/plain; charset=utf-8\r\nContent-Disposition: attachment; filename=\"\(safeName)\"\r\nContent-Length: \(text.utf8.count)\r\nConnection: close\r\n\r\n"
        var packet = Data(headers.utf8)
        packet.append(Data(text.utf8))
        connection.send(content: packet, completion: .contentProcessed { _ in connection.cancel() })
    }

    private func sendRawFile(connection: NWConnection, fileURL: URL, downloadName: String) {
        guard let data = try? Data(contentsOf: fileURL) else {
            sendResponse(connection: connection, status: "404 Not Found", contentType: "text/plain", body: Data("Dosya bulunamadi".utf8))
            return
        }
        let safeName = downloadName.replacingOccurrences(of: "\"", with: "")
        let encodedName = downloadName.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? safeName
        let header = "HTTP/1.1 200 OK\r\nContent-Type: application/octet-stream\r\nContent-Disposition: attachment; filename=\"\(safeName)\"; filename*=UTF-8''\(encodedName)\r\nContent-Length: \(data.count)\r\nConnection: close\r\n\r\n"
        var packet = Data(header.utf8)
        packet.append(data)
        DispatchQueue.main.async {
            self.lastLog = "Gönderildi (Kayıpsız): \(downloadName)"
        }
        connection.send(content: packet, completion: .contentProcessed { _ in
            connection.cancel()
        })
    }

    private func sendResponse(connection: NWConnection, status: String, contentType: String, body: Data) {
        let header = "HTTP/1.1 \(status)\r\nContent-Type: \(contentType)\r\nContent-Length: \(body.count)\r\nAccess-Control-Allow-Origin: *\r\nConnection: close\r\n\r\n"
        var response = Data(header.utf8)
        response.append(body)
        connection.send(content: response, completion: .contentProcessed { _ in
            connection.cancel()
        })
    }

    // MARK: Local Wi-Fi IP Address

    static func getWiFiAddress() -> String? {
        var address: String?
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        if getifaddrs(&ifaddr) == 0 {
            var ptr = ifaddr
            while ptr != nil {
                defer { ptr = ptr?.pointee.ifa_next }
                guard let interface = ptr?.pointee else { continue }
                let addrFamily = interface.ifa_addr.pointee.sa_family
                if addrFamily == UInt8(AF_INET) {
                    let name = String(cString: interface.ifa_name)
                    if name == "en0" || name == "en1" {
                        var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                        getnameinfo(interface.ifa_addr, socklen_t(interface.ifa_addr.pointee.sa_len),
                                    &hostname, socklen_t(hostname.count), nil, socklen_t(0), NI_NUMERICHOST)
                        address = String(cString: hostname)
                    }
                }
            }
            freeifaddrs(ifaddr)
        }
        return address
    }

    // MARK: Bidirectional Web UI (PC & Samsung Android)

    static let webPageHTML: String = """
    <!DOCTYPE html>
    <html lang="tr">
    <head>
      <meta charset="UTF-8">
      <meta name="viewport" content="width=device-width, initial-scale=1.0">
      <title>Müzik Çalar Pro Stüdyo — Kayıpsız Wi-Fi Transfer</title>
      <style>
        * { box-sizing: border-box; font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', sans-serif; }
        body { margin: 0; background: #0f1014; color: #f4f4f6; padding: 18px; max-width: 780px; margin: auto; }
        h1 { font-size: 22px; margin: 4px 0 6px; }
        .sub { color: #9ca3af; font-size: 13px; margin-bottom: 18px; }
        .card { background: #1a1c24; border: 1px solid rgba(255,255,255,0.08); border-radius: 16px; padding: 16px; margin-bottom: 16px; }
        .drop { border: 2px dashed #f55c73; border-radius: 14px; padding: 24px 14px; text-align: center; cursor: pointer; background: rgba(245,92,115,0.07); }
        .drop input { display: none; }
        .btn { background: #f55c73; color: #fff; border: none; padding: 10px 16px; border-radius: 10px; font-weight: 600; cursor: pointer; text-decoration: none; font-size: 13px; display: inline-block; }
        .btn-amber { background: #faae3d; color: #111; }
        .row { display: flex; justify-content: space-between; align-items: center; gap: 10px; padding: 10px 0; border-bottom: 1px solid rgba(255,255,255,0.07); }
        .row:last-child { border-bottom: none; }
        .badge { font-size: 11px; background: rgba(255,255,255,0.1); padding: 2px 7px; border-radius: 6px; color: #d1d5db; }
        #status { margin-top: 10px; font-size: 13px; color: #38cceb; }
        .section-title { font-size: 15px; font-weight: 700; margin: 0 0 10px; display: flex; justify-content: space-between; align-items: center; }
      </style>
    </head>
    <body>
      <h1>Müzik Çalar Pro Stüdyo</h1>
      <div class="sub">Çift Yönlü Kayıpsız Wi-Fi Transferi — MP3, FLAC, WAV, M4A, LRC (Orijinal Kalite)</div>

      <div class="card">
        <div class="section-title">iPhone'a Gönder (Yükle)</div>
        <label class="drop">
          <div style="font-size:15px;font-weight:600;margin-bottom:6px;">Dosya Seç veya Buraya Bırak</div>
          <div style="font-size:12px;color:#9ca3af;">Bilgisayardan veya Samsung telefondan kayıpsız aktar</div>
          <input id="fileInput" type="file" multiple accept=".mp3,.flac,.wav,.m4a,.aac,.lrc,audio/*">
        </label>
        <div id="status"></div>
      </div>

      <div class="card">
        <div class="section-title">
          <span>iPhone'dan İndir (Kütüphane)</span>
          <span id="songCount" class="badge">0</span>
        </div>
        <div id="songList">Yükleniyor...</div>
      </div>

      <div class="card">
        <div class="section-title">
          <span>Stüdyo Notları & Ses Taslakları (DAW İçin)</span>
          <span id="studioCount" class="badge">0</span>
        </div>
        <div id="studioList">Yükleniyor...</div>
      </div>

      <script>
        async function loadSongs() {
          const res = await fetch('/songs');
          const list = await res.json();
          document.getElementById('songCount').textContent = list.length + ' dosya';
          const el = document.getElementById('songList');
          if (!list.length) { el.innerHTML = '<div style="color:#9ca3af;font-size:13px;">Henüz parça yok.</div>'; return; }
          el.innerHTML = list.map(s => `
            <div class="row">
              <div>
                <div style="font-weight:600;font-size:14px;">${s.title}</div>
                <div style="font-size:12px;color:#9ca3af;">${s.ext} · ${s.sizeMB}</div>
              </div>
              <a class="btn" href="/download/${encodeURIComponent(s.fileName)}">İndir</a>
            </div>
          `).join('');
        }

        async function loadStudio() {
          const res = await fetch('/studio');
          const list = await res.json();
          document.getElementById('studioCount').textContent = list.length + ' proje';
          const el = document.getElementById('studioList');
          if (!list.length) { el.innerHTML = '<div style="color:#9ca3af;font-size:13px;">Henüz stüdyo notu yok.</div>'; return; }
          el.innerHTML = list.map(n => `
            <div class="row" style="flex-direction:column;align-items:stretch;">
              <div style="display:flex;justify-content:space-between;align-items:center;">
                <div>
                  <div style="font-weight:600;font-size:14px;">${n.title}</div>
                  <div style="font-size:12px;color:#9ca3af;">${n.meta || 'Stüdyo Notu'}</div>
                </div>
                <a class="btn btn-amber" href="/download-note/${n.id}">Sözler (.txt)</a>
              </div>
              ${n.takes.map(t => `
                <div style="display:flex;justify-content:space-between;align-items:center;margin-top:8px;padding-left:10px;border-left:2px solid #faae3d;">
                  <span style="font-size:13px;">🎙️ ${t.title} (${t.duration})</span>
                  <a class="btn" style="padding:6px 10px;font-size:12px;" href="/download-take/${encodeURIComponent(t.fileName)}">Take İndir (.m4a)</a>
                </div>
              `).join('')}
            </div>
          `).join('');
        }

        document.getElementById('fileInput').addEventListener('change', async (e) => {
          const files = Array.from(e.target.files);
          const status = document.getElementById('status');
          for (let i = 0; i < files.length; i++) {
            const f = files[i];
            status.textContent = `Gönderiliyor (${i+1}/${files.length}): ${f.name}...`;
            const buf = await f.arrayBuffer();
            await fetch('/upload?name=' + encodeURIComponent(f.name), {
              method: 'POST',
              headers: { 'Content-Type': 'application/octet-stream' },
              body: buf
            });
          }
          status.textContent = 'Tamamlandı! Tüm dosyalar kayıpsız aktarıldı.';
          loadSongs();
        });

        loadSongs();
        loadStudio();
      </script>
    </body>
    </html>
    """
}
