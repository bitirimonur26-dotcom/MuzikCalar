import Foundation
import Network

final class WifiTransferServer: ObservableObject {
    @Published var isRunning = false
    @Published var serverURL: String = ""
    @Published var lastReceivedFile: String = ""

    private var listener: NWListener?
    private let queue = DispatchQueue(label: "wifi.transfer.server")
    var onFileReceived: ((URL) -> Void)?

    func start() {
        stop()
        do {
            let port = NWEndpoint.Port(rawValue: 8080)!
            let listener = try NWListener(using: .tcp, on: port)
            listener.stateUpdateHandler = { [weak self] state in
                DispatchQueue.main.async {
                    switch state {
                    case .ready:
                        self?.isRunning = true
                        let ip = Self.getWiFiAddress() ?? "iPhone-IP"
                        self?.serverURL = "http://\(ip):8080"
                    case .failed, .cancelled:
                        self?.isRunning = false
                    default:
                        break
                    }
                }
            }
            listener.newConnectionHandler = { [weak self] conn in
                self?.handleConnection(conn)
            }
            listener.start(queue: queue)
            self.listener = listener
        } catch {
            DispatchQueue.main.async {
                self.isRunning = false
            }
        }
    }

    func stop() {
        listener?.cancel()
        listener = nil
        DispatchQueue.main.async {
            self.isRunning = false
            self.serverURL = ""
        }
    }

    private func handleConnection(_ conn: NWConnection) {
        conn.start(queue: queue)
        var buffer = Data()
        var headersParsed = false
        var method = ""
        var path = ""
        var contentLength = 0
        var receivedBodyBytes = 0
        var fileHandle: FileHandle?
        var targetURL: URL?

        func finishResponse(status: String, contentType: String, body: Data) {
            let header = "HTTP/1.1 \(status)\r\nContent-Type: \(contentType)\r\nContent-Length: \(body.count)\r\nConnection: close\r\n\r\n"
            var response = Data(header.utf8)
            response.append(body)
            conn.send(content: response, completion: .contentProcessed { _ in
                conn.cancel()
            })
        }

        func receiveNext() {
            conn.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self] data, _, isComplete, error in
                if let data = data, !data.isEmpty {
                    if !headersParsed {
                        buffer.append(data)
                        if let range = buffer.range(of: Data("\r\n\r\n".utf8)) {
                            headersParsed = true
                            let headerData = buffer.subdata(in: 0..<range.lowerBound)
                            let remainder = buffer.subdata(in: range.upperBound..<buffer.count)
                            buffer.removeAll()

                            let headerText = String(data: headerData, encoding: .utf8) ?? ""
                            let lines = headerText.components(separatedBy: "\r\n")
                            if let first = lines.first {
                                let parts = first.split(separator: " ")
                                if parts.count >= 2 {
                                    method = String(parts[0])
                                    path = String(parts[1])
                                }
                            }

                            var rawName = "sarki_\(Int(Date().timeIntervalSince1970)).mp3"
                            for line in lines.dropFirst() {
                                let lower = line.lowercased()
                                if lower.hasPrefix("content-length:"),
                                   let val = Int(line.split(separator: ":").dropFirst().joined().trimmingCharacters(in: .whitespaces)) {
                                    contentLength = val
                                } else if lower.hasPrefix("x-file-name:") {
                                    let encoded = line.split(separator: ":").dropFirst().joined(separator: ":").trimmingCharacters(in: .whitespaces)
                                    if let decoded = encoded.removingPercentEncoding, !decoded.isEmpty {
                                        rawName = URL(fileURLWithPath: decoded).lastPathComponent
                                    }
                                }
                            }

                            if method == "GET" {
                                let html = Self.webPageHTML
                                finishResponse(status: "200 OK", contentType: "text/html; charset=utf-8", body: Data(html.utf8))
                                return
                            }

                            if method == "POST" && path == "/upload" {
                                let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                                    .appendingPathComponent("MusicFiles")
                                try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                                let dest = folder.appendingPathComponent(rawName)
                                FileManager.default.createFile(atPath: dest.path, contents: nil)
                                fileHandle = try? FileHandle(forWritingTo: dest)
                                targetURL = dest

                                if !remainder.isEmpty {
                                    fileHandle?.write(remainder)
                                    receivedBodyBytes += remainder.count
                                }
                                if receivedBodyBytes >= contentLength {
                                    try? fileHandle?.close()
                                    if let url = targetURL {
                                        DispatchQueue.main.async {
                                            self?.lastReceivedFile = rawName
                                            self?.onFileReceived?(url)
                                        }
                                    }
                                    finishResponse(status: "200 OK", contentType: "text/plain; charset=utf-8", body: Data("OK".utf8))
                                    return
                                }
                            } else {
                                finishResponse(status: "404 Not Found", contentType: "text/plain", body: Data("Not Found".utf8))
                                return
                            }
                        }
                    } else if method == "POST" {
                        fileHandle?.write(data)
                        receivedBodyBytes += data.count
                        if receivedBodyBytes >= contentLength {
                            try? fileHandle?.close()
                            if let url = targetURL {
                                let fileName = url.lastPathComponent
                                DispatchQueue.main.async {
                                    self?.lastReceivedFile = fileName
                                    self?.onFileReceived?(url)
                                }
                            }
                            finishResponse(status: "200 OK", contentType: "text/plain; charset=utf-8", body: Data("OK".utf8))
                            return
                        }
                    }
                }

                if error != nil || isComplete {
                    try? fileHandle?.close()
                    conn.cancel()
                } else {
                    receiveNext()
                }
            }
        }
        receiveNext()
    }

    private static func getWiFiAddress() -> String? {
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
                    if name == "en0" {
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

    private static let webPageHTML = """
    <!DOCTYPE html><html lang="tr"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
    <title>Müzik Çalar - Wi-Fi Aktarım</title>
    <style>
      body{font-family:-apple-system,sans-serif;background:#121215;color:#fff;display:flex;justify-content:center;align-items:center;min-height:100vh;margin:0;padding:20px}
      .box{background:#1e1e24;padding:28px;border-radius:20px;max-width:420px;width:100%;text-align:center}
      h2{margin-top:0;color:#f55c73}
      .drop{border:2px dashed #f55c73;border-radius:14px;padding:30px 16px;margin:18px 0;cursor:pointer}
      button{background:#f55c73;color:#fff;border:none;padding:12px 22px;border-radius:999px;font-size:15px;font-weight:600;cursor:pointer}
      #status{margin-top:14px;font-size:14px;color:#b8b8c4}
    </style></head><body><div class="box">
      <h2>Müzik Çalar Wi-Fi Aktarım</h2>
      <p>MP3, FLAC veya WAV dosyalarını seçip iPhone'a kablosuz gönder.</p>
      <div class="drop" onclick="document.getElementById('f').click()">Dosya Seçmek İçin Tıkla</div>
      <input id="f" type="file" multiple accept="audio/*" style="display:none">
      <div id="status"></div>
    </div><script>
      const f=document.getElementById('f'), st=document.getElementById('status');
      f.onchange=async()=>{
        for(const file of f.files){
          st.textContent='Gönderiliyor: '+file.name;
          await fetch('/upload',{method:'POST',headers:{'X-File-Name':encodeURIComponent(file.name)},body:file});
        }
        st.textContent='Tamamlandı! '+f.files.length+' dosya iPhone kütüphanene eklendi.';
      };
    </script></body></html>
    """
}