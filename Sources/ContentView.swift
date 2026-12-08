import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @ObservedObject var player: MusicPlayerManager
    @Binding var themeModeRaw: String
    @Environment(\.colorScheme) private var scheme

    @State private var selectedTab = 0
    @State private var showFileImporter = false
    @State private var showNowPlaying = false
    @State private var showWifiSheet = false
    @State private var searchText = ""

    var body: some View {
        ZStack(alignment: .bottom) {
            AppTheme.background(scheme).ignoresSafeArea()

            TabView(selection: $selectedTab) {
                LibraryView(
                    player: player,
                    themeModeRaw: $themeModeRaw,
                    searchText: $searchText,
                    showFileImporter: $showFileImporter,
                    showWifiSheet: $showWifiSheet
                )
                .tag(0)
                .tabItem { Label("Kütüphane", systemImage: "music.note.house.fill") }

                PlaylistsView(player: player)
                    .tag(1)
                    .tabItem { Label("Listeler", systemImage: "music.note.list") }

                FavoritesView(player: player)
                    .tag(2)
                    .tabItem { Label("Favoriler", systemImage: "heart.fill") }
            }
            .tint(AppTheme.accent)

            if player.currentSong != nil {
                MiniPlayerBar(player: player) {
                    showNowPlaying = true
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 56)
            }
        }
        .fileImporter(
            isPresented: $showFileImporter,
            allowedContentTypes: [.audio],
            allowsMultipleSelection: true
        ) { result in
            if case .success(let urls) = result {
                player.importAudioFiles(urls: urls)
            }
        }
        .sheet(isPresented: $showNowPlaying) {
            NowPlayingSheet(player: player)
        }
        .sheet(isPresented: $showWifiSheet) {
            WifiTransferSheet(player: player)
        }
    }
}

struct ArtworkThumb: View {
    let song: SongItem?
    let size: CGFloat
    let cornerRadius: CGFloat
    var isActive: Bool = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ZStack {
            if let img = song?.artworkImage {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFill()
                    .frame(width: size, height: size)
                    .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
            } else {
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(isActive ? AppTheme.accent : AppTheme.cardElevated(scheme))
                    .frame(width: size, height: size)
                Image(systemName: "music.note")
                    .font(.system(size: size * 0.4))
                    .foregroundStyle(isActive ? .white : AppTheme.accent)
            }
        }
    }
}

struct LibraryView: View {
    @ObservedObject var player: MusicPlayerManager
    @Binding var themeModeRaw: String
    @Binding var searchText: String
    @Binding var showFileImporter: Bool
    @Binding var showWifiSheet: Bool
    @Environment(\.colorScheme) private var scheme

    var filteredSongs: [SongItem] {
        let base = player.sortedSongs(from: player.songs)
        if searchText.trimmingCharacters(in: .whitespaces).isEmpty {
            return base
        }
        return base.filter {
            $0.title.localizedCaseInsensitiveContains(searchText) ||
            $0.artist.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background(scheme).ignoresSafeArea()

                if player.songs.isEmpty {
                    VStack(spacing: 16) {
                        Image(systemName: "music.note.list")
                            .font(.system(size: 54))
                            .foregroundStyle(AppTheme.accent)
                        Text("Henüz şarkı eklenmedi")
                            .font(.title3.bold())
                            .foregroundStyle(AppTheme.textPrimary(scheme))
                        Text("iPhone Dosyalar'dan veya Wi-Fi üzerinden PC'den MP3, FLAC veya WAV gönderebilirsin.")
                            .font(.subheadline)
                            .multilineTextAlignment(.center)
                            .foregroundStyle(AppTheme.textSecondary(scheme))
                            .padding(.horizontal, 32)
                        HStack(spacing: 12) {
                            Button {
                                showFileImporter = true
                            } label: {
                                Label("Dosyalardan", systemImage: "folder.fill")
                                    .font(.subheadline.bold())
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 11)
                                    .background(AppTheme.accent)
                                    .foregroundStyle(.white)
                                    .clipShape(Capsule())
                            }
                            Button {
                                showWifiSheet = true
                            } label: {
                                Label("Wi-Fi Aktar", systemImage: "wifi")
                                    .font(.subheadline.bold())
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 11)
                                    .background(AppTheme.card(scheme))
                                    .foregroundStyle(AppTheme.textPrimary(scheme))
                                    .clipShape(Capsule())
                            }
                        }
                    }
                } else {
                    ScrollView {
                        LazyVStack(spacing: 10) {
                            ForEach(filteredSongs) { song in
                                SongRowView(player: player, song: song, contextSongs: filteredSongs)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.bottom, 90)
                    }
                }
            }
            .navigationTitle("Kütüphane")
            .searchable(text: $searchText, prompt: "Şarkı veya sanatçı ara...")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    HStack(spacing: 14) {
                        Menu {
                            ForEach(AppThemeMode.allCases) { mode in
                                Button {
                                    themeModeRaw = mode.rawValue
                                } label: {
                                    if themeModeRaw == mode.rawValue {
                                        Label(mode.rawValue, systemImage: "checkmark")
                                    } else {
                                        Text(mode.rawValue)
                                    }
                                }
                            }
                        } label: {
                            Image(systemName: scheme == .dark ? "moon.stars.fill" : "sun.max.fill")
                                .foregroundStyle(AppTheme.accent)
                        }

                        Menu {
                            ForEach(SongSortOrder.allCases) { order in
                                Button {
                                    player.setSortOrder(order)
                                } label: {
                                    if player.sortOrder == order {
                                        Label(order.rawValue, systemImage: "checkmark")
                                    } else {
                                        Text(order.rawValue)
                                    }
                                }
                            }
                        } label: {
                            Image(systemName: "arrow.up.arrow.down")
                                .foregroundStyle(AppTheme.accent)
                        }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button {
                            showFileImporter = true
                        } label: {
                            Label("Dosyalardan Seç", systemImage: "folder")
                        }
                        Button {
                            showWifiSheet = true
                        } label: {
                            Label("PC'den Wi-Fi ile Gönder", systemImage: "wifi")
                        }
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title3)
                            .foregroundStyle(AppTheme.accent)
                    }
                }
            }
        }
    }
}

struct SongRowView: View {
    @ObservedObject var player: MusicPlayerManager
    let song: SongItem
    var playlistID: UUID? = nil
    var contextSongs: [SongItem]? = nil
    @Environment(\.colorScheme) private var scheme

    @State private var showEditAlert = false
    @State private var editTitle = ""
    @State private var editArtist = ""

    var isCurrent: Bool { player.currentSong?.id == song.id }

    var body: some View {
        HStack(spacing: 12) {
            ArtworkThumb(song: song, size: 46, cornerRadius: 10, isActive: isCurrent)

            VStack(alignment: .leading, spacing: 4) {
                Text(song.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(isCurrent ? AppTheme.accent : AppTheme.textPrimary(scheme))
                    .lineLimit(1)
                HStack(spacing: 6) {
                    Text(song.fileExtension)
                        .font(.caption2.bold())
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(AppTheme.accent.opacity(0.16))
                        .foregroundStyle(AppTheme.accent)
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                    Text(song.artist)
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary(scheme))
                        .lineLimit(1)
                    Text("• \(formatTime(song.duration))")
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary(scheme))
                }
            }

            Spacer()

            Button {
                player.toggleFavorite(songID: song.id)
            } label: {
                Image(systemName: song.isFavorite ? "heart.fill" : "heart")
                    .foregroundStyle(song.isFavorite ? AppTheme.accent : AppTheme.textSecondary(scheme))
            }

            Menu {
                Button {
                    player.playNextUp(song)
                } label: {
                    Label("Bundan Sonra Çal", systemImage: "text.insert")
                }
                Button {
                    player.addToQueue(song)
                } label: {
                    Label("Sıraya Ekle", systemImage: "text.append")
                }
                Button {
                    editTitle = song.title
                    editArtist = song.artist
                    showEditAlert = true
                } label: {
                    Label("Bilgileri Düzenle", systemImage: "pencil")
                }
                if !player.playlists.isEmpty {
                    Menu("Listeye Ekle") {
                        ForEach(player.playlists) { list in
                            Button(list.name) {
                                player.addSong(song.id, to: list.id)
                            }
                        }
                    }
                }
                if let pID = playlistID {
                    Button("Bu Listeden Çıkar", role: .destructive) {
                        player.removeSong(song.id, from: pID)
                    }
                }
                Button("Kütüphaneden Sil", role: .destructive) {
                    player.deleteSong(songID: song.id)
                }
            } label: {
                Image(systemName: "ellipsis")
                    .foregroundStyle(AppTheme.textSecondary(scheme))
                    .padding(6)
            }
        }
        .padding(10)
        .background(AppTheme.card(scheme))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .contentShape(Rectangle())
        .onTapGesture {
            player.play(song: song, context: contextSongs)
        }
        .alert("Şarkı Bilgilerini Düzenle", isPresented: $showEditAlert) {
            TextField("Şarkı adı", text: $editTitle)
            TextField("Sanatçı", text: $editArtist)
            Button("Kaydet") {
                player.updateSongMetadata(songID: song.id, title: editTitle, artist: editArtist)
            }
            Button("İptal", role: .cancel) {}
        }
    }
}

struct MiniPlayerBar: View {
    @ObservedObject var player: MusicPlayerManager
    var onTap: () -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 12) {
            ArtworkThumb(song: player.currentSong, size: 40, cornerRadius: 8, isActive: true)

            VStack(alignment: .leading, spacing: 2) {
                Text(player.currentSong?.title ?? "")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.textPrimary(scheme))
                    .lineLimit(1)
                Text(player.currentSong?.artist ?? "")
                    .font(.caption2)
                    .foregroundStyle(AppTheme.textSecondary(scheme))
                    .lineLimit(1)
            }

            Spacer()

            Button {
                player.togglePlayPause()
            } label: {
                Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                    .font(.title3)
                    .foregroundStyle(AppTheme.textPrimary(scheme))
                    .padding(6)
            }

            Button {
                player.playNext()
            } label: {
                Image(systemName: "forward.fill")
                    .font(.body)
                    .foregroundStyle(AppTheme.textPrimary(scheme))
                    .padding(6)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.15), radius: 8, y: 4)
        .onTapGesture { onTap() }
    }
}

struct NowPlayingSheet: View {
    @ObservedObject var player: MusicPlayerManager
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dismiss) private var dismiss
    @State private var showEQSheet = false
    @State private var showQueueSheet = false
    @State private var isDraggingSlider = false
    @State private var dragTime: TimeInterval = 0

    private let speedOptions: [Float] = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0]
    private let crossfadeOptions: [Double] = [0, 2, 4, 6]

    var body: some View {
        ZStack {
            AppTheme.background(scheme).ignoresSafeArea()

            VStack(spacing: 18) {
                HStack {
                    Button { dismiss() } label: {
                        Image(systemName: "chevron.down")
                            .font(.title3.bold())
                            .foregroundStyle(AppTheme.textSecondary(scheme))
                    }
                    Spacer()
                    Text("Şimdi Çalıyor")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppTheme.textSecondary(scheme))
                    Spacer()
                    HStack(spacing: 14) {
                        Menu {
                            ForEach(crossfadeOptions, id: \.self) { sec in
                                Button {
                                    player.setCrossfade(sec)
                                } label: {
                                    let label = sec == 0 ? "Yumuşak Geçiş: Kapalı" : "Yumuşak Geçiş: \(Int(sec)) sn"
                                    if player.crossfadeSeconds == sec {
                                        Label(label, systemImage: "checkmark")
                                    } else {
                                        Text(label)
                                    }
                                }
                            }
                        } label: {
                            Image(systemName: "waveform.path")
                                .font(.title3)
                                .foregroundStyle(player.crossfadeSeconds > 0 ? AppTheme.accent : AppTheme.textSecondary(scheme))
                        }

                        Menu {
                            Button("15 Dakika") { player.setSleepTimer(minutes: 15) }
                            Button("30 Dakika") { player.setSleepTimer(minutes: 30) }
                            Button("45 Dakika") { player.setSleepTimer(minutes: 45) }
                            Button("60 Dakika") { player.setSleepTimer(minutes: 60) }
                            Button {
                                player.stopAfterCurrentTrack.toggle()
                            } label: {
                                Label("Bu Şarkıdan Sonra Dur", systemImage: player.stopAfterCurrentTrack ? "checkmark" : "stop.circle")
                            }
                            if player.sleepRemainingSeconds != nil {
                                Button("Zamanlayıcıyı Kapat", role: .destructive) {
                                    player.setSleepTimer(minutes: nil)
                                }
                            }
                        } label: {
                            Image(systemName: (player.sleepRemainingSeconds != nil || player.stopAfterCurrentTrack) ? "moon.zzz.fill" : "moon.zzz")
                                .font(.title3)
                                .foregroundStyle((player.sleepRemainingSeconds != nil || player.stopAfterCurrentTrack) ? AppTheme.accent : AppTheme.textSecondary(scheme))
                        }
                    }
                }
                .padding(.top, 8)

                if let sec = player.sleepRemainingSeconds {
                    Text("Uyku sayacı: \(sec / 60):\(String(format: "%02d", sec % 60))")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(AppTheme.accent)
                } else if player.stopAfterCurrentTrack {
                    Text("Bu şarkı bitince duracak")
                        .font(.caption)
                        .foregroundStyle(AppTheme.accent)
                }

                Spacer()

                Group {
                    if let img = player.currentSong?.artworkImage {
                        Image(uiImage: img)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 225, height: 225)
                            .clipShape(RoundedRectangle(cornerRadius: 28))
                    } else {
                        ZStack {
                            RoundedRectangle(cornerRadius: 28)
                                .fill(
                                    LinearGradient(
                                        colors: [AppTheme.accent, Color.purple.opacity(0.85)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .frame(width: 225, height: 225)
                            Image(systemName: "music.quarternote.3")
                                .font(.system(size: 72))
                                .foregroundStyle(.white.opacity(0.92))
                        }
                    }
                }
                .shadow(color: AppTheme.accent.opacity(0.32), radius: 22, y: 10)

                Spacer()

                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(player.currentSong?.title ?? "Parça Seçilmedi")
                            .font(.title2.bold())
                            .foregroundStyle(AppTheme.textPrimary(scheme))
                            .lineLimit(1)
                        Text("\(player.currentSong?.artist ?? "") • \(player.currentSong?.fileExtension ?? "")")
                            .font(.subheadline)
                            .foregroundStyle(AppTheme.accent)
                            .lineLimit(1)
                    }
                    Spacer()
                    if let song = player.currentSong {
                        Button {
                            player.toggleFavorite(songID: song.id)
                        } label: {
                            Image(systemName: song.isFavorite ? "heart.fill" : "heart")
                                .font(.title2)
                                .foregroundStyle(song.isFavorite ? AppTheme.accent : AppTheme.textSecondary(scheme))
                        }
                    }
                }

                VStack(spacing: 6) {
                    Slider(
                        value: Binding(
                            get: { isDraggingSlider ? dragTime : player.currentTime },
                            set: { dragTime = $0 }
                        ),
                        in: 0...max(player.duration, 1),
                        onEditingChanged: { editing in
                            isDraggingSlider = editing
                            if !editing {
                                player.seek(to: dragTime)
                            }
                        }
                    )
                    .tint(AppTheme.accent)

                    HStack {
                        Text(formatTime(isDraggingSlider ? dragTime : player.currentTime))
                        Spacer()
                        Text(formatTime(player.duration))
                    }
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(AppTheme.textSecondary(scheme))
                }

                HStack(spacing: 24) {
                    Button { player.isShuffle.toggle() } label: {
                        Image(systemName: "shuffle")
                            .font(.title3)
                            .foregroundStyle(player.isShuffle ? AppTheme.accent : AppTheme.textSecondary(scheme))
                    }
                    Button { player.playPrevious() } label: {
                        Image(systemName: "backward.end.fill")
                            .font(.title)
                            .foregroundStyle(AppTheme.textPrimary(scheme))
                    }
                    Button { player.togglePlayPause() } label: {
                        ZStack {
                            Circle()
                                .fill(AppTheme.accent)
                                .frame(width: 66, height: 66)
                            Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                                .font(.title)
                                .foregroundStyle(.white)
                        }
                    }
                    Button { player.playNext() } label: {
                        Image(systemName: "forward.end.fill")
                            .font(.title)
                            .foregroundStyle(AppTheme.textPrimary(scheme))
                    }
                    Button { player.isRepeat.toggle() } label: {
                        Image(systemName: "repeat")
                            .font(.title3)
                            .foregroundStyle(player.isRepeat ? AppTheme.accent : AppTheme.textSecondary(scheme))
                    }
                }

                HStack(spacing: 22) {
                    Button { player.skip(by: -15) } label: {
                        Image(systemName: "gobackward.15")
                            .font(.title3)
                            .foregroundStyle(AppTheme.textSecondary(scheme))
                    }

                    Menu {
                        ForEach(speedOptions, id: \.self) { rate in
                            Button {
                                player.setPlaybackRate(rate)
                            } label: {
                                let label = String(format: "%.2gx", rate)
                                if player.playbackRate == rate {
                                    Label(label, systemImage: "checkmark")
                                } else {
                                    Text(label)
                                }
                            }
                        }
                    } label: {
                        Text(String(format: "%.2gx", player.playbackRate))
                            .font(.caption.monospacedDigit().bold())
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(AppTheme.card(scheme))
                            .foregroundStyle(player.playbackRate == 1.0 ? AppTheme.textPrimary(scheme) : AppTheme.accent)
                            .clipShape(Capsule())
                    }

                    Button { player.skip(by: 15) } label: {
                        Image(systemName: "goforward.15")
                            .font(.title3)
                            .foregroundStyle(AppTheme.textSecondary(scheme))
                    }
                }

                HStack(spacing: 12) {
                    Button {
                        showEQSheet = true
                    } label: {
                        Label("EQ & Sözler", systemImage: "slider.vertical.3")
                            .font(.subheadline.weight(.medium))
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .background(AppTheme.card(scheme))
                            .foregroundStyle(AppTheme.textPrimary(scheme))
                            .clipShape(Capsule())
                    }

                    Button {
                        showQueueSheet = true
                    } label: {
                        Label("Sıradaki (\(player.upNextQueue.count))", systemImage: "list.bullet")
                            .font(.subheadline.weight(.medium))
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .background(AppTheme.card(scheme))
                            .foregroundStyle(AppTheme.textPrimary(scheme))
                            .clipShape(Capsule())
                    }
                }
                .padding(.bottom, 10)
            }
            .padding(.horizontal, 24)
        }
        .sheet(isPresented: $showEQSheet) {
            EqualizerAndLyricsSheet(player: player)
        }
        .sheet(isPresented: $showQueueSheet) {
            QueueSheet(player: player)
        }
    }
}

struct QueueSheet: View {
    @ObservedObject var player: MusicPlayerManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if player.upNextQueue.isEmpty {
                    Text("Sırada bekleyen şarkı yok. Kütüphaneden üç noktaya basıp 'Bundan Sonra Çal' diyebilirsin.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(player.upNextQueue) { song in
                        HStack {
                            ArtworkThumb(song: song, size: 38, cornerRadius: 8)
                            VStack(alignment: .leading) {
                                Text(song.title).font(.subheadline.bold())
                                Text(song.artist).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                    .onMove(perform: player.moveQueue)
                    .onDelete(perform: player.removeFromQueue)
                }
            }
            .navigationTitle("Sıradaki Şarkılar")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { EditButton() }
                ToolbarItem(placement: .topBarTrailing) { Button("Bitti") { dismiss() } }
            }
        }
    }
}

struct WifiTransferSheet: View {
    @ObservedObject var player: MusicPlayerManager
    @StateObject private var server = WifiTransferServer()
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background(scheme).ignoresSafeArea()
                VStack(spacing: 20) {
                    Image(systemName: "wifi")
                        .font(.system(size: 56))
                        .foregroundStyle(AppTheme.accent)
                    Text("PC'den Kablosuz Müzik Aktar")
                        .font(.title3.bold())
                        .foregroundStyle(AppTheme.textPrimary(scheme))
                    Text("iPhone ve bilgisayarın aynı Wi-Fi ağındayken aşağıdaki adresi bilgisayar tarayıcına yaz:")
                        .font(.subheadline)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(AppTheme.textSecondary(scheme))
                        .padding(.horizontal)

                    if server.isRunning {
                        Text(server.serverURL)
                            .font(.title3.monospaced().bold())
                            .padding()
                            .background(AppTheme.card(scheme))
                            .foregroundStyle(AppTheme.accent)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .textSelection(.enabled)
                    } else {
                        ProgressView("Sunucu başlatılıyor...")
                    }

                    if !server.lastReceivedFile.isEmpty {
                        Label("Son alınan: \(server.lastReceivedFile)", systemImage: "checkmark.circle.fill")
                            .font(.subheadline)
                            .foregroundStyle(.green)
                    }

                    Text("Aktarım bitene kadar bu ekranı açık tut.")
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary(scheme))
                }
                .padding()
            }
            .navigationTitle("Wi-Fi Aktarım")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Kapat") { dismiss() }
                        .foregroundStyle(AppTheme.accent)
                }
            }
            .onAppear {
                server.onFileReceived = { url in
                    player.registerLocalFile(at: url)
                }
                server.start()
            }
            .onDisappear {
                server.stop()
            }
        }
    }
}

struct EqualizerAndLyricsSheet: View {
    @ObservedObject var player: MusicPlayerManager
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dismiss) private var dismiss
    @State private var mode = 0
    @State private var showLyricsImporter = false

    private var activeLyricID: UUID? {
        player.parsedLyrics.last { $0.time <= player.currentTime }?.id
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background(scheme).ignoresSafeArea()

                VStack(spacing: 16) {
                    Picker("Mod", selection: $mode) {
                        Text("Ekolayzır (EQ)").tag(0)
                        Text("Şarkı Sözü").tag(1)
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal)

                    if mode == 0 {
                        ScrollView {
                            VStack(spacing: 18) {
                                HStack(alignment: .bottom, spacing: 18) {
                                    ForEach(0..<5, id: \.self) { i in
                                        VStack(spacing: 6) {
                                            ZStack(alignment: .bottom) {
                                                RoundedRectangle(cornerRadius: 6)
                                                    .fill(AppTheme.cardElevated(scheme))
                                                    .frame(width: 14, height: 100)
                                                RoundedRectangle(cornerRadius: 6)
                                                    .fill(AppTheme.accent)
                                                    .frame(width: 14, height: max(8, CGFloat((player.eqGains[i] + 12) / 24) * 100))
                                            }
                                            Text(EQPreset.bandLabels[i])
                                                .font(.caption2)
                                                .foregroundStyle(AppTheme.textSecondary(scheme))
                                        }
                                    }
                                }
                                .padding()
                                .frame(maxWidth: .infinity)
                                .background(AppTheme.card(scheme))
                                .clipShape(RoundedRectangle(cornerRadius: 16))
                                .padding(.horizontal)

                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 10) {
                                        ForEach(EQPreset.allPresets) { preset in
                                            Button {
                                                player.applyPreset(preset)
                                            } label: {
                                                Text(preset.name)
                                                    .font(.subheadline.weight(.medium))
                                                    .padding(.horizontal, 14)
                                                    .padding(.vertical, 8)
                                                    .background(player.selectedPresetID == preset.id ? AppTheme.accent : AppTheme.card(scheme))
                                                    .foregroundStyle(player.selectedPresetID == preset.id ? .white : AppTheme.textPrimary(scheme))
                                                    .clipShape(Capsule())
                                            }
                                        }
                                    }
                                    .padding(.horizontal)
                                }

                                VStack(spacing: 12) {
                                    ForEach(0..<5, id: \.self) { i in
                                        HStack {
                                            Text(EQPreset.bandLabels[i])
                                                .font(.caption.monospacedDigit())
                                                .frame(width: 48, alignment: .leading)
                                                .foregroundStyle(AppTheme.textSecondary(scheme))
                                            Slider(
                                                value: Binding(
                                                    get: { Double(player.eqGains[i]) },
                                                    set: { player.updateBand(index: i, gain: Float($0)) }
                                                ),
                                                in: -12...12,
                                                step: 0.5
                                            )
                                            .tint(AppTheme.accent)
                                            Text(String(format: "%+.0f dB", player.eqGains[i]))
                                                .font(.caption.monospacedDigit())
                                                .frame(width: 48, alignment: .trailing)
                                                .foregroundStyle(AppTheme.textPrimary(scheme))
                                        }
                                    }
                                }
                                .padding()
                                .background(AppTheme.card(scheme))
                                .clipShape(RoundedRectangle(cornerRadius: 16))
                                .padding(.horizontal)
                            }
                            .padding(.bottom, 24)
                        }
                    } else {
                        VStack(spacing: 14) {
                            if player.parsedLyrics.isEmpty {
                                Spacer()
                                Image(systemName: "text.quote")
                                    .font(.system(size: 46))
                                    .foregroundStyle(AppTheme.accent)
                                Text("Bu şarkı için söz eklenmemiş")
                                    .font(.headline)
                                    .foregroundStyle(AppTheme.textPrimary(scheme))
                                Button {
                                    showLyricsImporter = true
                                } label: {
                                    Label(".lrc Dosyası Seç", systemImage: "doc.text")
                                        .padding(.horizontal, 18)
                                        .padding(.vertical, 10)
                                        .background(AppTheme.accent)
                                        .foregroundStyle(.white)
                                        .clipShape(Capsule())
                                }
                                Spacer()
                            } else {
                                ScrollViewReader { proxy in
                                    ScrollView {
                                        LazyVStack(alignment: .leading, spacing: 14) {
                                            ForEach(player.parsedLyrics) { line in
                                                let isActive = activeLyricID == line.id
                                                Text(line.text)
                                                    .font(isActive ? .title3.bold() : .body)
                                                    .foregroundStyle(isActive ? AppTheme.accent : AppTheme.textSecondary(scheme))
                                                    .id(line.id)
                                                    .onTapGesture {
                                                        player.seek(to: line.time)
                                                    }
                                            }
                                        }
                                        .padding()
                                    }
                                    .onChange(of: activeLyricID) { newID in
                                        if let id = newID {
                                            withAnimation(.easeInOut(duration: 0.3)) {
                                                proxy.scrollTo(id, anchor: .center)
                                            }
                                        }
                                    }
                                }
                                Button("Başka .lrc Dosyası Yükle") {
                                    showLyricsImporter = true
                                }
                                .font(.footnote)
                                .foregroundStyle(AppTheme.accent)
                                .padding(.bottom, 12)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Ekolayzır & Sözler")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Bitti") { dismiss() }
                        .foregroundStyle(AppTheme.accent)
                }
            }
            .fileImporter(
                isPresented: $showLyricsImporter,
                allowedContentTypes: [UTType(filenameExtension: "lrc") ?? .plainText, .plainText],
                allowsMultipleSelection: false
            ) { result in
                if case .success(let urls) = result, let url = urls.first, let songID = player.currentSong?.id {
                    let accessing = url.startAccessingSecurityScopedResource()
                    defer { if accessing { url.stopAccessingSecurityScopedResource() } }
                    if let content = try? String(contentsOf: url, encoding: .utf8) {
                        player.attachLyrics(to: songID, lrcContent: content)
                    }
                }
            }
        }
    }
}

struct PlaylistsView: View {
    @ObservedObject var player: MusicPlayerManager
    @Environment(\.colorScheme) private var scheme
    @State private var showNewAlert = false
    @State private var newName = ""

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background(scheme).ignoresSafeArea()

                if player.playlists.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "music.note.list")
                            .font(.system(size: 48))
                            .foregroundStyle(AppTheme.accent)
                        Text("Henüz çalma listesi yok")
                            .foregroundStyle(AppTheme.textSecondary(scheme))
                    }
                } else {
                    List {
                        ForEach(player.playlists) { playlist in
                            NavigationLink(playlist.name) {
                                PlaylistDetailView(player: player, playlistID: playlist.id)
                            }
                        }
                        .onDelete(perform: player.deletePlaylists)
                    }
                    .scrollContentBackground(.hidden)
                }
            }
            .navigationTitle("Listeler")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        newName = ""
                        showNewAlert = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title3)
                            .foregroundStyle(AppTheme.accent)
                    }
                }
            }
            .alert("Yeni Çalma Listesi", isPresented: $showNewAlert) {
                TextField("Liste adı", text: $newName)
                Button("Oluştur") { player.createPlaylist(name: newName) }
                Button("İptal", role: .cancel) {}
            }
        }
    }
}

struct PlaylistDetailView: View {
    @ObservedObject var player: MusicPlayerManager
    let playlistID: UUID
    @Environment(\.colorScheme) private var scheme

    var playlist: PlaylistItem? {
        player.playlists.first { $0.id == playlistID }
    }

    var body: some View {
        ZStack {
            AppTheme.background(scheme).ignoresSafeArea()
            if let playlist = playlist {
                let listSongs = player.songs.filter { playlist.songIDs.contains($0.id) }
                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(listSongs) { song in
                            SongRowView(player: player, song: song, playlistID: playlist.id, contextSongs: listSongs)
                        }
                    }
                    .padding()
                }
            }
        }
        .navigationTitle(playlist?.name ?? "Liste")
    }
}

struct FavoritesView: View {
    @ObservedObject var player: MusicPlayerManager
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background(scheme).ignoresSafeArea()
                let favs = player.songs.filter { $0.isFavorite }
                if favs.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "heart")
                            .font(.system(size: 48))
                            .foregroundStyle(AppTheme.accent)
                        Text("Henüz favori şarkın yok")
                            .foregroundStyle(AppTheme.textSecondary(scheme))
                    }
                } else {
                    ScrollView {
                        LazyVStack(spacing: 10) {
                            ForEach(favs) { song in
                                SongRowView(player: player, song: song, contextSongs: favs)
                            }
                        }
                        .padding()
                    }
                }
            }
            .navigationTitle("Favoriler")
        }
    }
}

func formatTime(_ time: TimeInterval) -> String {
    guard time.isFinite && time >= 0 else { return "0:00" }
    let total = Int(time)
    return String(format: "%d:%02d", total / 60, total % 60)
}