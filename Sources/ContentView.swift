import SwiftUI
import AVKit
import UniformTypeIdentifiers
import CoreImage.CIFilterBuiltins

enum MainListTab: String, CaseIterable, Identifiable {
    case library = "Kütüphane"
    case playlists = "Listeler"
    case studioNotes = "Stüdyo Not"
    var id: String { rawValue }
}

// MARK: - Root ContentView (Pro Stüdyo v2.0)

struct ContentView: View {
    @EnvironmentObject var design: DesignStore
    @EnvironmentObject var audioEngine: AudioEngine
    @EnvironmentObject var studioManager: StudioManager
    @StateObject private var wifiServer = WifiTransferServer()

    @State private var activeTab: MainListTab = .library
    @State private var showSearchDrawer: Bool = false
    @State private var searchText: String = ""
    @State private var favOnly: Bool = false
    @State private var showSortSheet: Bool = false

    // Navigation & Sheets
    @State private var showNowPlaying: Bool = false
    @State private var showQuickCapture: Bool = false
    @State private var showSettingsSheet: Bool = false
    @State private var showWifiSheet: Bool = false
    @State private var showFileImporter: Bool = false
    @State private var showNewPlaylistCustomizer: Bool = false

    // Active Song / Playlist / Note Modals
    @State private var menuSong: Song? = nil
    @State private var infoSong: Song? = nil
    @State private var addToPlaylistSong: Song? = nil
    @State private var shareFileURL: URL? = nil

    @State private var menuPlaylist: Playlist? = nil
    @State private var editingPlaylist: Playlist? = nil
    @State private var selectedPlaylist: Playlist? = nil

    @State private var menuNote: StudioNote? = nil
    @State private var editingNoteAppearance: StudioNote? = nil
    @State private var previewNote: StudioNote? = nil
    @State private var activeStudioModNote: StudioNote? = nil

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                design.bg.ignoresSafeArea()

                VStack(spacing: 0) {
                    // Top Icon Bar (Mode Pill + Reorderable Utility Icons; Wi-Fi next to Settings)
                    topIconBar

                    if showSearchDrawer {
                        HStack(spacing: 8) {
                            Image(systemName: "magnifyingglass").foregroundColor(design.textSecondary)
                            TextField("Şarkı veya sanatçı ara...", text: $searchText)
                                .font(design.font(13.5))
                                .foregroundColor(design.textPrimary)
                            if !searchText.isEmpty {
                                Button { searchText = "" } label: {
                                    Image(systemName: "xmark.circle.fill").foregroundColor(design.textSecondary)
                                }
                                .buttonStyle(TactilePlainButtonStyle())
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(design.surface))
                        .padding(.horizontal, 12)
                        .padding(.bottom, 8)
                    }

                    // 3 Tabs: Kütüphane | Listeler | Stüdyo Not
                    tabStrip

                    // Active Tab Content
                    if activeTab == .library {
                        libraryListView
                    } else if activeTab == .playlists {
                        playlistsListView
                    } else {
                        studioNotesListView
                    }
                }

                // Calm Floating "Anlık Stüdyo" Pill (Çevresi Sakin, Göz Önü)
                VStack(spacing: 10) {
                    HStack {
                        Spacer()
                        Button {
                            showQuickCapture = true
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "mic.badge.plus")
                                    .font(.system(size: 15, weight: .bold))
                                Text("Anlık Stüdyo")
                                    .font(design.font(12, weight: .bold))
                            }
                            .foregroundColor(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .liquidAqua(enabled: design.config.liquidAquaEnabled, tint: design.studio, baseSurface: design.studio, radius: 999, isActive: true)
                        }
                        .buttonStyle(TactilePlainButtonStyle())
                        .padding(.trailing, 14)
                    }

                    // Bottom Mini Player with Live Listening Progress Bar
                    miniPlayerBar
                }
                .padding(.bottom, design.config.dockedMiniPlayer ? 0 : 8)

                // Status Toast Banner
                if let msg = audioEngine.statusMessage ?? studioManager.studioStatus {
                    VStack {
                        Spacer()
                        Text(msg)
                            .font(design.font(12, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 9)
                            .background(Capsule().fill(Color.black.opacity(0.84)))
                            .padding(.bottom, 138)
                    }
                    .allowsHitTesting(false)
                    .transition(.opacity)
                }
            }
            .navigationBarHidden(true)
            .navigationDestination(isPresented: Binding(
                get: { activeStudioModNote != nil },
                set: { if !$0 { activeStudioModNote = nil } }
            )) {
                if let note = activeStudioModNote {
                    StudioNoteEditorView(note: note)
                }
            }
            .navigationDestination(isPresented: Binding(
                get: { selectedPlaylist != nil },
                set: { if !$0 { selectedPlaylist = nil } }
            )) {
                if let pl = selectedPlaylist {
                    PlaylistDetailView(playlist: pl)
                }
            }
        }
        // Full Player (Swipe-down from "Şimdi Çalıyor" header)
        .fullScreenCover(isPresented: $showNowPlaying) {
            NowPlayingSheet(onOpenStudioMod: {
                showNowPlaying = false
                if let song = audioEngine.currentSong {
                    let note = studioManager.findOrCreateNote(for: song)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                        activeStudioModNote = note
                    }
                }
            }, onOpenQuickCapture: {
                showNowPlaying = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                    showQuickCapture = true
                }
            }, onOpenEQ: {
                showNowPlaying = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                    showSettingsSheet = true
                }
            })
        }
        // Quick Capture
        .sheet(isPresented: $showQuickCapture) {
            QuickCaptureSheet()
        }
        // EQ & Settings
        .sheet(isPresented: $showSettingsSheet) {
            EQAndSettingsSheet()
        }
        // Wi-Fi Transfer
        .sheet(isPresented: $showWifiSheet) {
            WifiTransferSheet(server: wifiServer)
        }
        // Sort Sheet (Outside-Tap Dismiss)
        .sheet(isPresented: $showSortSheet) {
            SortOptionsSheet()
                .presentationDetents([.height(310)])
                .presentationDragIndicator(.visible)
        }
        // Song (...) Mini Menu (Outside-Tap Dismiss)
        .sheet(item: $menuSong) { song in
            SongActionMiniSheet(
                song: song,
                onPlayNext: { audioEngine.playNext(song) },
                onAddToPlaylist: { addToPlaylistSong = song },
                onShare: { shareFileURL = song.fileURL },
                onOpenStudioMod: {
                    let note = studioManager.findOrCreateNote(for: song)
                    activeStudioModNote = note
                },
                onShowInfo: { infoSong = song },
                onRemove: { audioEngine.deleteSong(song) }
            )
            .presentationDetents([.height(415)])
            .presentationDragIndicator(.visible)
        }
        // Song Info Mini Sheet
        .sheet(item: $infoSong) { song in
            SongInfoMiniSheet(song: song)
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
        }
        // Add to Playlist
        .sheet(item: $addToPlaylistSong) { song in
            AddToPlaylistSheet(song: song)
                .presentationDetents([.medium])
        }
        // Playlist (...) Mini Menu
        .sheet(item: $menuPlaylist) { pl in
            CollectionActionSheet(
                title: "\(pl.icon) \(pl.name)",
                subtitle: "\(pl.songFileNames.count) parça",
                onShare: {
                    if let url = audioEngine.exportPlaylistsBackupFile() { shareFileURL = url }
                },
                onEdit: { editingPlaylist = pl },
                onDelete: { audioEngine.deletePlaylist(pl) }
            )
            .presentationDetents([.height(260)])
            .presentationDragIndicator(.visible)
        }
        // Edit Playlist Icon/Color/Pattern
        .sheet(item: $editingPlaylist) { pl in
            AppearanceCustomizerSheet(
                heading: "Liste Özelleştir",
                titleText: pl.name,
                selectedIcon: pl.icon,
                selectedColorHex: pl.colorHex,
                selectedPattern: CardPatternStyle(rawValue: pl.patternRaw) ?? .gradient
            ) { name, icon, colorHex, patternRaw in
                audioEngine.updatePlaylistAppearance(id: pl.id, name: name, icon: icon, colorHex: colorHex, patternRaw: patternRaw)
            }
        }
        // Create New Playlist Customizer
        .sheet(isPresented: $showNewPlaylistCustomizer) {
            AppearanceCustomizerSheet(
                heading: "Yeni Liste Oluştur",
                titleText: "",
                selectedIcon: "🎧",
                selectedColorHex: "#F55C73",
                selectedPattern: .gradient
            ) { name, icon, colorHex, patternRaw in
                audioEngine.createPlaylist(name: name.isEmpty ? "Yeni Liste" : name, icon: icon, colorHex: colorHex, patternRaw: patternRaw)
            }
        }
        // Studio Note (...) Mini Menu
        .sheet(item: $menuNote) { note in
            CollectionActionSheet(
                title: "\(note.icon) \(note.title)",
                subtitle: "\(note.takes.count) ses · \(note.warnings.count) uyarı",
                onShare: {
                    if let url = studioManager.exportNoteAsTXTFile(note) { shareFileURL = url }
                },
                onEdit: { editingNoteAppearance = note },
                onDelete: { studioManager.deleteNote(note) }
            )
            .presentationDetents([.height(260)])
            .presentationDragIndicator(.visible)
        }
        // Edit Note Appearance
        .sheet(item: $editingNoteAppearance) { note in
            AppearanceCustomizerSheet(
                heading: "Not Görünümü Özelleştir",
                titleText: note.title,
                selectedIcon: note.icon,
                selectedColorHex: note.colorHex,
                selectedPattern: CardPatternStyle(rawValue: note.patternRaw) ?? .gradient
            ) { name, icon, colorHex, patternRaw in
                studioManager.updateNoteAppearance(noteId: note.id, title: name, icon: icon, colorHex: colorHex, patternRaw: patternRaw)
            }
        }
        // Studio Note Read-Only Preview -> Düzenle opens StüdyoMod
        .sheet(item: $previewNote) { note in
            StudioNotePreviewSheet(note: note) {
                activeStudioModNote = note
            }
        }
        // Share Sheet
        .sheet(item: Binding(
            get: { shareFileURL.map { ExportURLItem(url: $0) } },
            set: { if $0 == nil { shareFileURL = nil } }
        )) { item in
            ShareSheet(items: [item.url])
        }
        // File Importer (Audio + Lyrics)
        .fileImporter(
            isPresented: $showFileImporter,
            allowedContentTypes: [.audio, .plainText, .data],
            allowsMultipleSelection: true
        ) { result in
            if case .success(let urls) = result {
                audioEngine.importFiles(urls: urls)
            }
        }
    }

    // MARK: - Top Bar
    private var topIconBar: some View {
        HStack(spacing: 8) {
            // Mode Pill (Çalar | Stüdyo)
            HStack(spacing: 3) {
                Button {
                    activeTab = .library
                } label: {
                    Image(systemName: "headphones")
                        .font(.system(size: CGFloat(design.config.iconSize) * 0.78, weight: .bold))
                        .foregroundColor(activeTab != .studioNotes ? .white : design.textSecondary)
                        .frame(width: 32, height: 30)
                        .liquidAqua(enabled: design.config.liquidAquaEnabled && activeTab != .studioNotes, tint: design.accent, baseSurface: .clear, radius: 10, isActive: activeTab != .studioNotes)
                }
                .buttonStyle(TactilePlainButtonStyle())

                Button {
                    activeTab = .studioNotes
                } label: {
                    Image(systemName: "mic")
                        .font(.system(size: CGFloat(design.config.iconSize) * 0.78, weight: .bold))
                        .foregroundColor(activeTab == .studioNotes ? .black : design.textSecondary)
                        .frame(width: 32, height: 30)
                        .liquidAqua(enabled: design.config.liquidAquaEnabled && activeTab == .studioNotes, tint: design.studio, baseSurface: .clear, radius: 10, isActive: activeTab == .studioNotes)
                }
                .buttonStyle(TactilePlainButtonStyle())
            }
            .padding(3)
            .liquidAqua(enabled: design.config.liquidAquaEnabled, tint: design.surface, baseSurface: design.surface, radius: 13)

            Spacer(minLength: 4)

            // Reorderable Utility Icons (Wi-Fi sits next to Settings by default)
            HStack(spacing: 6) {
                ForEach(design.config.topIconOrder) { key in
                    Button {
                        handleTopIconTap(key)
                    } label: {
                        let isFavActive = (key == .fav && favOnly)
                        Image(systemName: key == .fav && favOnly ? "heart.fill" : key.sfSymbol)
                            .font(.system(size: CGFloat(design.config.iconSize) * 0.80, weight: .semibold))
                            .foregroundColor(
                                isFavActive ? .white :
                                key == .wifi ? design.cyan : design.textPrimary
                            )
                            .frame(width: 35, height: 35)
                            .liquidAqua(enabled: design.config.liquidAquaEnabled, tint: design.accent, baseSurface: design.surface, radius: 12, isActive: isFavActive)
                    }
                    .buttonStyle(TactilePlainButtonStyle())
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 8)
        .padding(.bottom, 8)
    }

    private func handleTopIconTap(_ key: TopUtilIconKey) {
        switch key {
        case .search:
            withAnimation(.easeOut(duration: 0.16)) { showSearchDrawer.toggle() }
        case .fav:
            favOnly.toggle()
        case .sort:
            showSortSheet = true
        case .add:
            // Context-smart "+" button
            if activeTab == .playlists {
                showNewPlaylistCustomizer = true
            } else if activeTab == .studioNotes {
                let n = studioManager.createNote(title: "Yeni Stüdyo Notu", linkedSong: audioEngine.currentSong)
                activeStudioModNote = n
            } else {
                showFileImporter = true
            }
        case .wifi:
            showWifiSheet = true
        case .settings:
            showSettingsSheet = true
        }
    }

    // MARK: - 3-Tab Strip
    private var tabStrip: some View {
        HStack(spacing: 4) {
            ForEach(MainListTab.allCases) { tab in
                Button {
                    withAnimation(.easeOut(duration: 0.15)) { activeTab = tab }
                } label: {
                    Text(tab.rawValue)
                        .font(design.font(12.5, weight: .bold))
                        .foregroundColor(activeTab == tab ? design.textPrimary : design.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .fill(activeTab == tab ? design.elevated : Color.clear)
                        )
                }
                .buttonStyle(TactilePlainButtonStyle())
            }
        }
        .padding(4)
        .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(design.surface))
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
    }

    // MARK: - Library List (Right-swipe = Bundan Sonra Çal, Left-swipe = Listenin En Altına Gönder)
    private var filteredSongs: [Song] {
        var list = audioEngine.sortedSongs
        if favOnly { list = list.filter { audioEngine.isFavorite($0) } }
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if !q.isEmpty {
            list = list.filter { $0.title.lowercased().contains(q) || $0.artist.lowercased().contains(q) }
        }
        return list
    }

    private var libraryListView: some View {
        VStack(spacing: 6) {
            // Folder Category Filter Pills (Tümü · Şarkılar · Beatler)
            HStack(spacing: 6) {
                ForEach(["Tümü", "Şarkılar", "Beatler"], id: \.self) { cat in
                    Button {
                        audioEngine.libraryFilter = cat
                    } label: {
                        Text(cat)
                            .font(design.font(11, weight: .bold))
                            .foregroundColor(audioEngine.libraryFilter == cat ? .white : design.textSecondary)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(audioEngine.libraryFilter == cat ? design.accent : design.surface))
                    }
                    .buttonStyle(TactilePlainButtonStyle())
                }
                Spacer()
                Text("\(filteredSongs.count) parça")
                    .font(design.font(11, weight: .semibold))
                    .foregroundColor(design.textSecondary)
            }
            .padding(.horizontal, 14)

            if filteredSongs.isEmpty {
                Spacer()
                VStack(spacing: 10) {
                    Image(systemName: "music.note.list")
                        .font(.system(size: 38))
                        .foregroundColor(design.textSecondary)
                    Text("Henüz parça yok")
                        .font(design.font(15, weight: .bold))
                        .foregroundColor(design.textPrimary)
                    Text("Üstteki + tuşundan veya Wi-Fi'dan şarkı/beat ekleyebilirsin.")
                        .font(design.font(12))
                        .foregroundColor(design.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .padding(32)
                Spacer()
            } else {
                List {
                    ForEach(filteredSongs) { song in
                        songRowCard(song)
                            .listRowInsets(EdgeInsets(top: CGFloat(design.config.rowSpacing) / 2, leading: 12, bottom: CGFloat(design.config.rowSpacing) / 2, trailing: 12))
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                            // Right swipe -> Bundan Sonra Çal
                            .swipeActions(edge: .leading, allowsFullSwipe: true) {
                                Button {
                                    audioEngine.playNext(song)
                                } label: {
                                    Label("Bundan Sonra", systemImage: "text.insert")
                                }
                                .tint(design.studio)
                            }
                            // Left swipe -> Silmesin, Listenin En Altına Gitsin!
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                Button {
                                    audioEngine.moveSongToBottom(song)
                                } label: {
                                    Label("Sona Al", systemImage: "arrow.down.to.line")
                                }
                                .tint(.indigo)
                            }
                    }
                    Color.clear.frame(height: 155)
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }
        }
    }

    private func songRowCard(_ song: Song) -> some View {
        let isCurrent = audioEngine.currentSong?.id == song.id
        let radius = CGFloat(design.config.cardCornerRadius)
        let pad = CGFloat(design.config.rowPadding)

        return HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: radius * 0.56, style: .continuous)
                    .fill(isCurrent ? design.accent.opacity(0.20) : design.elevated)
                Image(systemName: isCurrent && audioEngine.isPlaying ? "waveform" : "music.note")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(isCurrent ? design.accent : design.textSecondary)
            }
            .frame(width: 38, height: 38)

            VStack(alignment: .leading, spacing: 2) {
                Text(song.title)
                    .font(design.font(CGFloat(design.config.titleFontSize), weight: .bold))
                    .foregroundColor(isCurrent ? design.accent : design.textPrimary)
                    .lineLimit(1)

                HStack(spacing: 5) {
                    Text("\(song.artist) · (\(AudioEngine.formatTime(song.duration)))")
                        .font(design.font(10.5))
                        .foregroundColor(design.textSecondary)
                        .lineLimit(1)
                    let plays = audioEngine.playCount(for: song)
                    if audioEngine.sortOption == .mostPlayed || plays > 0 {
                        Text("\(plays)×")
                            .font(design.font(9.5, weight: .bold))
                            .foregroundColor(design.studio)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Capsule().fill(design.studio.opacity(0.18)))
                    }
                }
            }

            Spacer(minLength: 4)

            HStack(spacing: 4) {
                if design.config.showRowShare {
                    Button { shareFileURL = song.fileURL } label: {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundColor(design.textSecondary)
                            .frame(width: 28, height: 28)
                            .liquidAqua(enabled: design.config.liquidAquaEnabled, tint: design.surface, baseSurface: design.elevated, radius: 9)
                    }
                    .buttonStyle(TactilePlainButtonStyle())
                }
                if design.config.showRowHeart {
                    let fav = audioEngine.isFavorite(song)
                    Button { audioEngine.toggleFavorite(song) } label: {
                        Image(systemName: fav ? "heart.fill" : "heart")
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundColor(fav ? design.accent : design.textSecondary)
                            .frame(width: 28, height: 28)
                            .liquidAqua(enabled: design.config.liquidAquaEnabled, tint: design.surface, baseSurface: design.elevated, radius: 9)
                    }
                    .buttonStyle(TactilePlainButtonStyle())
                }
                if design.config.showRowMenu {
                    Button { menuSong = song } label: {
                        Image(systemName: "ellipsis")
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundColor(design.textSecondary)
                            .frame(width: 28, height: 28)
                            .liquidAqua(enabled: design.config.liquidAquaEnabled, tint: design.surface, baseSurface: design.elevated, radius: 9)
                    }
                    .buttonStyle(TactilePlainButtonStyle())
                }
            }
        }
        .padding(.vertical, pad)
        .padding(.horizontal, pad + 5)
        .background(
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(design.surface)
                .shadow(color: design.config.cardShadow ? Color.black.opacity(0.16) : .clear, radius: 6, y: 3)
        )
        .overlay(
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .stroke(isCurrent ? design.accent : design.border, lineWidth: isCurrent ? 1.4 : 1)
        )
        .contentShape(Rectangle())
        .onTapGesture {
            audioEngine.playSong(song)
        }
    }

    // MARK: - Playlists Tab (with (...) Share / Delete / Edit Icon-Color-Pattern)
    private var playlistsListView: some View {
        ScrollView {
            LazyVStack(spacing: CGFloat(design.config.rowSpacing)) {
                ForEach(audioEngine.playlists) { pl in
                    HStack(spacing: 10) {
                        CustomBadgeArtView(
                            emoji: pl.icon,
                            colorHex: pl.colorHex,
                            pattern: CardPatternStyle(rawValue: pl.patternRaw) ?? .gradient,
                            size: 42,
                            cornerRadius: CGFloat(design.config.cardCornerRadius) * 0.56
                        )
                        VStack(alignment: .leading, spacing: 2) {
                            Text(pl.name)
                                .font(design.font(CGFloat(design.config.titleFontSize) + 1, weight: .bold))
                                .foregroundColor(design.textPrimary)
                            Text("\(pl.songFileNames.count) parça")
                                .font(design.font(11))
                                .foregroundColor(design.textSecondary)
                        }
                        Spacer()
                        Button { menuPlaylist = pl } label: {
                            Image(systemName: "ellipsis")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(design.textSecondary)
                                .frame(width: 30, height: 30)
                                .liquidAqua(enabled: design.config.liquidAquaEnabled, tint: design.surface, baseSurface: design.elevated, radius: 10)
                        }
                        .buttonStyle(TactilePlainButtonStyle())
                    }
                    .padding(CGFloat(design.config.rowPadding) + 4)
                    .background(RoundedRectangle(cornerRadius: CGFloat(design.config.cardCornerRadius), style: .continuous).fill(design.surface))
                    .overlay(RoundedRectangle(cornerRadius: CGFloat(design.config.cardCornerRadius), style: .continuous).stroke(design.border, lineWidth: 1))
                    .contentShape(Rectangle())
                    .onTapGesture { selectedPlaylist = pl }
                }

                Button { showNewPlaylistCustomizer = true } label: {
                    Label("Yeni Liste Oluştur (İkon · Renk · Desen)", systemImage: "plus.circle.fill")
                        .font(design.font(13, weight: .bold))
                        .foregroundColor(design.studio)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(design.surface))
                }
                .buttonStyle(TactilePlainButtonStyle())
                .padding(.top, 4)
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 155)
        }
    }

    // MARK: - Studio Notes Tab (Tap -> Read-Only Preview; (...) -> Share/Delete/Edit Icon-Color-Pattern)
    private var studioNotesListView: some View {
        ScrollView {
            LazyVStack(spacing: CGFloat(design.config.rowSpacing)) {
                ForEach(studioManager.notes) { note in
                    HStack(spacing: 10) {
                        CustomBadgeArtView(
                            emoji: note.icon,
                            colorHex: note.colorHex,
                            pattern: CardPatternStyle(rawValue: note.patternRaw) ?? .gradient,
                            size: 42,
                            cornerRadius: CGFloat(design.config.cardCornerRadius) * 0.56
                        )
                        VStack(alignment: .leading, spacing: 2) {
                            Text(note.title)
                                .font(design.font(CGFloat(design.config.titleFontSize) + 1, weight: .bold))
                                .foregroundColor(design.textPrimary)
                                .lineLimit(1)
                            Text("\(note.bpm.map { "\($0) BPM · " } ?? "")\(note.takes.count) ses · \(note.warnings.count) uyarı")
                                .font(design.font(11))
                                .foregroundColor(design.textSecondary)
                                .lineLimit(1)
                        }
                        Spacer()
                        Button { menuNote = note } label: {
                            Image(systemName: "ellipsis")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(design.textSecondary)
                                .frame(width: 30, height: 30)
                                .liquidAqua(enabled: design.config.liquidAquaEnabled, tint: design.surface, baseSurface: design.elevated, radius: 10)
                        }
                        .buttonStyle(TactilePlainButtonStyle())
                    }
                    .padding(CGFloat(design.config.rowPadding) + 4)
                    .background(RoundedRectangle(cornerRadius: CGFloat(design.config.cardCornerRadius), style: .continuous).fill(design.surface))
                    .overlay(RoundedRectangle(cornerRadius: CGFloat(design.config.cardCornerRadius), style: .continuous).stroke(design.border, lineWidth: 1))
                    .contentShape(Rectangle())
                    .onTapGesture {
                        // Opens Read-Only Preview; user taps "Düzenle" inside to enter StüdyoMod
                        previewNote = note
                    }
                }

                Button {
                    let n = studioManager.createNote(title: "Yeni Stüdyo Notu", linkedSong: audioEngine.currentSong)
                    activeStudioModNote = n
                } label: {
                    Label("Yeni StüdyoMod Projesi Başlat", systemImage: "plus.circle.fill")
                        .font(design.font(13, weight: .bold))
                        .foregroundColor(design.studio)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(design.surface))
                }
                .buttonStyle(TactilePlainButtonStyle())
                .padding(.top, 4)
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 155)
        }
    }

    // MARK: - Bottom Mini Player WITH Live Listening Progress Bar
    private var miniPlayerBar: some View {
        let progress = audioEngine.duration > 0 ? min(1.0, audioEngine.currentTime / audioEngine.duration) : 0
        let pct = Int(round(progress * 100))

        return VStack(spacing: 0) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Rectangle().fill(Color.white.opacity(0.10))
                    Rectangle()
                        .fill(LinearGradient(colors: [design.accent, design.studio], startPoint: .leading, endPoint: .trailing))
                        .frame(width: geo.size.width * progress)
                }
            }
            .frame(height: 3.5)

            HStack(spacing: 10) {
                Group {
                    if let art = audioEngine.currentArtwork ?? AppIconArtworkLoader.appIconImage {
                        Image(uiImage: art)
                            .resizable()
                            .scaledToFill()
                    } else {
                        ZStack {
                            design.elevated
                            Image(systemName: "headphones").foregroundColor(design.accent)
                        }
                    }
                }
                .frame(width: 40, height: 40)
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))

                VStack(alignment: .leading, spacing: 2) {
                    Text(audioEngine.currentSong?.title ?? "Şarkı Seçilmedi")
                        .font(design.font(13, weight: .bold))
                        .foregroundColor(design.textPrimary)
                        .lineLimit(1)
                    Text("\(audioEngine.currentSong?.artist ?? "Pro Stüdyo") · \(AudioEngine.formatTime(audioEngine.currentTime)) / \(AudioEngine.formatTime(audioEngine.duration)) (%\(pct))")
                        .font(design.font(10.5))
                        .foregroundColor(design.textSecondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                HStack(spacing: 6) {
                    Button { audioEngine.previousTrack() } label: {
                        Image(systemName: "backward.fill")
                            .font(.system(size: 14))
                            .foregroundColor(design.textPrimary)
                            .frame(width: 28, height: 28)
                    }
                    .buttonStyle(TactilePlainButtonStyle())

                    Button { audioEngine.togglePlayPause() } label: {
                        Image(systemName: audioEngine.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(.white)
                            .frame(width: 34, height: 34)
                            .liquidAqua(enabled: design.config.liquidAquaEnabled, tint: design.accent, baseSurface: design.accent, radius: 17, isActive: true)
                    }
                    .buttonStyle(TactilePlainButtonStyle())

                    Button { audioEngine.nextTrack() } label: {
                        Image(systemName: "forward.fill")
                            .font(.system(size: 14))
                            .foregroundColor(design.textPrimary)
                            .frame(width: 28, height: 28)
                    }
                    .buttonStyle(TactilePlainButtonStyle())
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
        }
        .background(design.surface.opacity(0.95))
        .clipShape(RoundedRectangle(cornerRadius: design.config.dockedMiniPlayer ? 0 : 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: design.config.dockedMiniPlayer ? 0 : 20, style: .continuous)
                .stroke(design.border, lineWidth: design.config.dockedMiniPlayer ? 0 : 1)
        )
        .shadow(color: Color.black.opacity(0.32), radius: 14, y: 6)
        .padding(.horizontal, design.config.dockedMiniPlayer ? 0 : 10)
        .contentShape(Rectangle())
        .onTapGesture {
            if audioEngine.currentSong != nil { showNowPlaying = true }
        }
    }
}

// MARK: - 2. OYNATICI (Swipe-Down from "Şimdi Çalıyor" + Artistic AppIcon + Liquid Aqua Transport Deck)

struct NowPlayingSheet: View {
    @EnvironmentObject var audioEngine: AudioEngine
    @EnvironmentObject var design: DesignStore
    @Environment(\.dismiss) private var dismiss

    let onOpenStudioMod: () -> Void
    let onOpenQuickCapture: () -> Void
    let onOpenEQ: () -> Void

    @State private var headerDragOffset: CGFloat = 0

    var body: some View {
        VStack(spacing: 14) {
            // Swipe-Down Dismiss Header (Locked ONLY to header so seek slider never conflicts!)
            VStack(spacing: 8) {
                Capsule()
                    .fill(design.textSecondary.opacity(0.45))
                    .frame(width: 42, height: 4.5)
                    .padding(.top, 8)

                HStack {
                    Button("‹ Kapat") { dismiss() }
                        .font(design.font(14, weight: .bold))
                        .foregroundColor(design.accent)
                        .buttonStyle(TactilePlainButtonStyle())
                    Spacer()
                    Text("Şimdi Çalıyor ↓")
                        .font(design.font(13.5, weight: .bold))
                        .foregroundColor(design.textPrimary)
                    Spacer()
                    Button("🎙️ StüdyoMod") { onOpenStudioMod() }
                        .font(design.font(13, weight: .bold))
                        .foregroundColor(design.studio)
                        .buttonStyle(TactilePlainButtonStyle())
                }
                .padding(.horizontal, 18)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 12)
                    .onChanged { val in
                        if val.translation.height > 0 {
                            headerDragOffset = min(220, val.translation.height)
                        }
                    }
                    .onEnded { val in
                        if val.translation.height > 75 {
                            dismiss()
                        } else {
                            withAnimation(.spring()) { headerDragOffset = 0 }
                        }
                    }
            )

            Spacer(minLength: 4)

            // Artistic Expanded AppIcon Cover (when song has no artwork)
            ZStack(alignment: .bottomTrailing) {
                if let art = audioEngine.currentArtwork {
                    Image(uiImage: art)
                        .resizable()
                        .scaledToFill()
                } else if let iconImg = AppIconArtworkLoader.appIconImage {
                    Image(uiImage: iconImg)
                        .resizable()
                        .scaledToFill()
                        .scaleEffect(1.06)
                } else {
                    LinearGradient(colors: [design.accent.opacity(0.6), design.studio.opacity(0.5)], startPoint: .topLeading, endPoint: .bottomTrailing)
                    Image(systemName: "headphones")
                        .font(.system(size: 74, weight: .bold))
                        .foregroundColor(.white)
                }

                // Glass Specular Sheen
                LinearGradient(
                    colors: [Color.white.opacity(0.24), Color.clear, Color.black.opacity(0.28)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .allowsHitTesting(false)

                if audioEngine.currentArtwork == nil {
                    Text("PRO STÜDYO")
                        .font(design.font(9.5, weight: .bold))
                        .foregroundColor(.white.opacity(0.9))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Color.black.opacity(0.45)))
                        .padding(12)
                }
            }
            .frame(width: 268, height: 268)
            .clipShape(RoundedRectangle(cornerRadius: CGFloat(design.config.playerArtRadius), style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: CGFloat(design.config.playerArtRadius), style: .continuous)
                    .stroke(Color.white.opacity(0.20), lineWidth: 1)
            )
            .shadow(
                color: design.config.playerAmbientGlow ? design.accent.opacity(0.32) : Color.black.opacity(0.26),
                radius: design.config.playerAmbientGlow ? 28 : 14,
                y: 12
            )

            // Title + Artist + Format / Karaoke Badges
            VStack(spacing: 4) {
                Text(audioEngine.currentSong?.title ?? "—")
                    .font(design.font(20, weight: .bold))
                    .foregroundColor(design.textPrimary)
                    .lineLimit(1)
                Text(audioEngine.currentSong?.artist ?? "Bilinmeyen Sanatçı")
                    .font(design.font(13.5))
                    .foregroundColor(design.textSecondary)
                HStack(spacing: 6) {
                    if !audioEngine.formatBadge.isEmpty {
                        Text(audioEngine.formatBadge)
                            .font(design.font(10.5, weight: .bold))
                            .foregroundColor(design.cyan)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(design.elevated))
                    }
                    if audioEngine.vocalReductionAmount > 0.01 {
                        Text("🎤 Vokal -%\(Int(round(audioEngine.vocalReductionAmount * 100)))")
                            .font(design.font(10.5, weight: .bold))
                            .foregroundColor(.green)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(Color.green.opacity(0.16)))
                    }
                }
                .padding(.top, 3)
            }
            .padding(.horizontal, 20)

            // Seek Slider
            VStack(spacing: 4) {
                Slider(
                    value: Binding(
                        get: { audioEngine.currentTime },
                        set: { audioEngine.seek(to: $0) }
                    ),
                    in: 0...max(1, audioEngine.duration)
                )
                .tint(design.accent)

                HStack {
                    Text(AudioEngine.formatTime(audioEngine.currentTime))
                    Spacer()
                    if audioEngine.isABLoopEnabled, let s = audioEngine.abLoopStart, let e = audioEngine.abLoopEnd {
                        Text("A–B: \(AudioEngine.formatTime(s))–\(AudioEngine.formatTime(e))")
                            .foregroundColor(design.cyan)
                            .fontWeight(.bold)
                        Spacer()
                    }
                    Text(AudioEngine.formatTime(audioEngine.duration))
                }
                .font(design.font(11.5))
                .foregroundColor(design.textSecondary)
            }
            .padding(.horizontal, 22)

            // Unified Professional Liquid Aqua Transport Deck
            HStack {
                Button { audioEngine.isShuffle.toggle() } label: {
                    Image(systemName: "shuffle")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(audioEngine.isShuffle ? design.accent : design.textSecondary)
                        .frame(width: 40, height: 40)
                }
                .buttonStyle(TactilePlainButtonStyle())

                Spacer()

                Button { audioEngine.previousTrack() } label: {
                    Image(systemName: "backward.fill")
                        .font(.system(size: 22))
                        .foregroundColor(design.textPrimary)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(TactilePlainButtonStyle())

                Spacer()

                Button { audioEngine.togglePlayPause() } label: {
                    Image(systemName: audioEngine.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 26, weight: .bold))
                        .foregroundColor(.white)
                        .frame(width: 62, height: 62)
                        .liquidAqua(enabled: design.config.liquidAquaEnabled, tint: design.accent, baseSurface: design.accent, radius: 31, isActive: true)
                }
                .buttonStyle(TactilePlainButtonStyle())

                Spacer()

                Button { audioEngine.nextTrack() } label: {
                    Image(systemName: "forward.fill")
                        .font(.system(size: 22))
                        .foregroundColor(design.textPrimary)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(TactilePlainButtonStyle())

                Spacer()

                Button {
                    let all = RepeatMode.allCases
                    if let idx = all.firstIndex(of: audioEngine.repeatMode) {
                        audioEngine.repeatMode = all[(idx + 1) % all.count]
                    }
                } label: {
                    Image(systemName: audioEngine.repeatMode.icon)
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(audioEngine.repeatMode == .off ? design.textSecondary : design.accent)
                        .frame(width: 40, height: 40)
                }
                .buttonStyle(TactilePlainButtonStyle())
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .liquidAqua(enabled: design.config.liquidAquaEnabled, tint: design.surface, baseSurface: design.surface, radius: 42)
            .padding(.horizontal, 20)

            // Quick Capture CTA
            Button { onOpenQuickCapture() } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("＋ Bu Ana Not / Ses Ekle")
                            .font(design.font(13, weight: .bold))
                        Text("Kilitli süre: \(AudioEngine.formatTime(audioEngine.currentTime)) · Şarkı durmadan kaydet")
                            .font(design.font(10.5))
                            .opacity(0.9)
                    }
                    Spacer()
                    Image(systemName: "mic.badge.plus").font(.system(size: 20, weight: .bold))
                }
                .foregroundColor(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(LinearGradient(colors: [design.studio, design.accent], startPoint: .leading, endPoint: .trailing))
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
            .buttonStyle(TactilePlainButtonStyle())
            .padding(.horizontal, 20)

            // Bottom Action Bar (AirPlay Route Picker · A-B · EQ)
            HStack(spacing: 10) {
                HStack(spacing: 6) {
                    AudioRoutePickerButton()
                        .frame(width: 24, height: 24)
                    Text(audioEngine.currentOutputName)
                        .font(design.font(12, weight: .bold))
                        .foregroundColor(design.textPrimary)
                        .lineLimit(1)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .liquidAqua(enabled: design.config.liquidAquaEnabled, tint: design.surface, baseSurface: design.surface, radius: 13)

                Spacer()

                Button { audioEngine.setABLoopPoint() } label: {
                    Text(audioEngine.isABLoopEnabled ? "A–B ✓" : "A–B")
                        .font(design.font(12, weight: .bold))
                        .foregroundColor(audioEngine.isABLoopEnabled ? .white : design.textPrimary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .liquidAqua(enabled: design.config.liquidAquaEnabled, tint: design.cyan, baseSurface: design.surface, radius: 12, isActive: audioEngine.isABLoopEnabled)
                }
                .buttonStyle(TactilePlainButtonStyle())

                Button { onOpenEQ() } label: {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(design.textPrimary)
                        .frame(width: 38, height: 36)
                        .liquidAqua(enabled: design.config.liquidAquaEnabled, tint: design.surface, baseSurface: design.surface, radius: 12)
                }
                .buttonStyle(TactilePlainButtonStyle())
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 16)
        }
        .background(design.bg.ignoresSafeArea())
        .offset(y: headerDragOffset)
    }
}

// MARK: - Supporting Sheets (Sort, Song Mini Menu, Song Info, Collection Menu, Add to Playlist, Playlist Detail)

struct SortOptionsSheet: View {
    @EnvironmentObject var audioEngine: AudioEngine
    @EnvironmentObject var design: DesignStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Sıralama Ölçütü")
                .font(design.font(15, weight: .bold))
                .foregroundColor(design.textPrimary)
                .padding(.horizontal, 16)
                .padding(.top, 14)

            ForEach(LibrarySortOption.allCases) { opt in
                Button {
                    audioEngine.sortOption = opt
                    dismiss()
                } label: {
                    HStack {
                        Text(opt.rawValue)
                            .font(design.font(14, weight: .semibold))
                            .foregroundColor(audioEngine.sortOption == opt ? design.accent : design.textPrimary)
                        Spacer()
                        if audioEngine.sortOption == opt {
                            Image(systemName: "checkmark.circle.fill").foregroundColor(design.accent)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(audioEngine.sortOption == opt ? design.accent.opacity(0.14) : Color.clear))
                }
                .buttonStyle(TactilePlainButtonStyle())
                .padding(.horizontal, 10)
            }

            Text("Uygulama içi sayaç: Bir şarkının en az %85'i dinlendiğinde dinleme sayısına otomatik +1 eklenir.")
                .font(design.font(11))
                .foregroundColor(design.textSecondary)
                .padding(.horizontal, 18)
                .padding(.top, 4)

            Spacer()
        }
        .background(design.surface.ignoresSafeArea())
    }
}

struct SongActionMiniSheet: View {
    @EnvironmentObject var audioEngine: AudioEngine
    @EnvironmentObject var design: DesignStore
    @Environment(\.dismiss) private var dismiss

    let song: Song
    let onPlayNext: () -> Void
    let onAddToPlaylist: () -> Void
    let onShare: () -> Void
    let onOpenStudioMod: () -> Void
    let onShowInfo: () -> Void
    let onRemove: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(song.title)
                        .font(design.font(15, weight: .bold))
                        .foregroundColor(design.textPrimary)
                        .lineLimit(1)
                    Text("\(song.artist) · 🔥 \(audioEngine.playCount(for: song)) dinlenme (%85+)")
                        .font(design.font(11.5, weight: .semibold))
                        .foregroundColor(design.studio)
                }
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 6)

            Divider().background(design.border)

            sheetRow("⏭️ Bundan Sonra Çal", tint: design.textPrimary) { dismiss(); onPlayNext() }
            sheetRow("➕ Listeye Ekle", tint: design.textPrimary) { dismiss(); DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { onAddToPlaylist() } }
            sheetRow("📤 Paylaş", tint: design.textPrimary) { dismiss(); DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { onShare() } }
            sheetRow("🎙️ Stüdyo Mod (Tüm Kayıt & AI)", tint: design.studio, highlight: true) { dismiss(); DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { onOpenStudioMod() } }
            sheetRow("ℹ️ Şarkı Bilgi (Tüm Özellikler)", tint: design.textPrimary) { dismiss(); DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { onShowInfo() } }
            sheetRow("🗑️ Kaldır", tint: .red) { dismiss(); onRemove() }

            Spacer()
        }
        .background(design.surface.ignoresSafeArea())
    }

    private func sheetRow(_ title: String, tint: Color, highlight: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title)
                    .font(design.font(13.5, weight: highlight ? .bold : .semibold))
                    .foregroundColor(tint)
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(highlight ? design.studio.opacity(0.14) : Color.clear))
        }
        .buttonStyle(TactilePlainButtonStyle())
        .padding(.horizontal, 10)
    }
}

struct SongInfoMiniSheet: View {
    @EnvironmentObject var audioEngine: AudioEngine
    @EnvironmentObject var design: DesignStore
    let song: Song

    private var fileSizeText: String {
        let bytes = (try? FileManager.default.attributesOfItem(atPath: song.fileURL.path)[.size] as? NSNumber)?.int64Value ?? 0
        return ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("ℹ️ \(song.title)")
                    .font(design.font(16, weight: .bold))
                    .foregroundColor(design.textPrimary)
                Text(song.artist)
                    .font(design.font(12.5))
                    .foregroundColor(design.textSecondary)

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                    infoTile("Dinlenme (%85+)", "🔥 \(audioEngine.playCount(for: song)) kez")
                    infoTile("Süre", AudioEngine.formatTime(song.duration))
                    infoTile("Format", song.fileURL.pathExtension.uppercased())
                    infoTile("Dosya Boyutu", fileSizeText)
                    infoTile("Klasör", "ProStudyoMod/\(song.folderCategory)")
                    infoTile("Eklenme Tarihi", song.dateAdded.formatted(date: .abbreviated, time: .omitted))
                }

                infoTile("Dosya Adı", song.fileName)
            }
            .padding(18)
        }
        .background(design.surface.ignoresSafeArea())
    }

    private func infoTile(_ k: String, _ v: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(k.uppercased())
                .font(design.font(9.5, weight: .bold))
                .foregroundColor(design.textSecondary)
            Text(v)
                .font(design.font(12.5, weight: .bold))
                .foregroundColor(design.textPrimary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(design.elevated))
    }
}

struct CollectionActionSheet: View {
    @EnvironmentObject var design: DesignStore
    @Environment(\.dismiss) private var dismiss

    let title: String
    let subtitle: String
    let onShare: () -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(design.font(15, weight: .bold)).foregroundColor(design.textPrimary)
                Text(subtitle).font(design.font(11.5)).foregroundColor(design.studio)
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)

            Divider().background(design.border)

            Button { dismiss(); DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { onShare() } } label: {
                Text("📤 Paylaş").font(design.font(14, weight: .semibold)).foregroundColor(design.textPrimary).frame(maxWidth: .infinity, alignment: .leading).padding(12)
            }.buttonStyle(TactilePlainButtonStyle()).padding(.horizontal, 10)

            Button { dismiss(); DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { onEdit() } } label: {
                Text("🎨 Düzenle (İkon · Renk · Desen)").font(design.font(14, weight: .bold)).foregroundColor(design.studio).frame(maxWidth: .infinity, alignment: .leading).padding(12)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(design.studio.opacity(0.14)))
            }.buttonStyle(TactilePlainButtonStyle()).padding(.horizontal, 10)

            Button { dismiss(); onDelete() } label: {
                Text("🗑️ Sil").font(design.font(14, weight: .semibold)).foregroundColor(.red).frame(maxWidth: .infinity, alignment: .leading).padding(12)
            }.buttonStyle(TactilePlainButtonStyle()).padding(.horizontal, 10)

            Spacer()
        }
        .background(design.surface.ignoresSafeArea())
    }
}

struct AddToPlaylistSheet: View {
    @EnvironmentObject var audioEngine: AudioEngine
    @EnvironmentObject var design: DesignStore
    @Environment(\.dismiss) private var dismiss
    let song: Song

    var body: some View {
        NavigationStack {
            List {
                ForEach(audioEngine.playlists) { pl in
                    Button {
                        audioEngine.addSong(song, to: pl.id)
                        dismiss()
                    } label: {
                        HStack {
                            Text("\(pl.icon) \(pl.name)")
                                .font(design.font(14, weight: .bold))
                                .foregroundColor(design.textPrimary)
                            Spacer()
                            Text("\(pl.songFileNames.count) parça")
                                .font(design.font(11.5))
                                .foregroundColor(design.textSecondary)
                        }
                    }
                    .buttonStyle(TactilePlainButtonStyle())
                }
            }
            .navigationTitle("Listeye Ekle")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Kapat") { dismiss() } } }
        }
    }
}

struct PlaylistDetailView: View {
    @EnvironmentObject var audioEngine: AudioEngine
    @EnvironmentObject var design: DesignStore
    let playlist: Playlist

    var body: some View {
        let items = audioEngine.songsInPlaylist(playlist)
        List {
            ForEach(items) { song in
                Button { audioEngine.playSong(song) } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(song.title).font(design.font(14, weight: .bold)).foregroundColor(design.textPrimary)
                        Text(song.artist).font(design.font(11.5)).foregroundColor(design.textSecondary)
                    }
                }
                .buttonStyle(TactilePlainButtonStyle())
                .swipeActions(edge: .trailing) {
                    Button(role: .destructive) {
                        audioEngine.removeSong(song.fileName, from: playlist.id)
                    } label: {
                        Label("Listeden Çıkar", systemImage: "minus.circle")
                    }
                }
            }
        }
        .navigationTitle("\(playlist.icon) \(playlist.name)")
    }
}

// MARK: - 5. EQ & AYARLAR (Device-Safe Standards, 10 SIL OFL Fonts, Visual Details, ProStudyoMod Folder & EQ)

struct EQAndSettingsSheet: View {
    @EnvironmentObject var design: DesignStore
    @EnvironmentObject var audioEngine: AudioEngine
    @Environment(\.dismiss) private var dismiss
    @State private var tab: Int = 0

    var body: some View {
        NavigationStack {
            VStack(spacing: 10) {
                Picker("Ayarlar", selection: $tab) {
                    Text("🎨 Görünüm & Dosya").tag(0)
                    Text("🎚️ EQ & Ses").tag(1)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 14)

                if tab == 0 {
                    appearanceSettingsScroll
                } else {
                    audioEQSettingsScroll
                }
            }
            .background(design.bg.ignoresSafeArea())
            .navigationTitle("EQ & Uygulama Ayarları")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Bitti") { dismiss() }
                        .font(design.font(14, weight: .bold))
                        .foregroundColor(design.studio)
                        .buttonStyle(TactilePlainButtonStyle())
                }
            }
        }
    }

    private var appearanceSettingsScroll: some View {
        let lim = design.config.deviceGuardrail
        return ScrollView {
            VStack(spacing: 12) {
                // Theme Presets + Liquid Aqua
                settingsCard("🎨 Tema & Cam İkonlar") {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                        ForEach(ThemePreset.allCases) { p in
                            Button {
                                design.config.preset = p
                            } label: {
                                Text(p.rawValue)
                                    .font(design.font(12, weight: .bold))
                                    .foregroundColor(design.config.preset == p ? .black : design.textPrimary)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 9)
                                    .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(design.config.preset == p ? design.studio : design.elevated))
                            }
                            .buttonStyle(TactilePlainButtonStyle())
                        }
                    }
                    Toggle("💧 Cam İkonlar (Liquid Aqua)", isOn: $design.config.liquidAquaEnabled)
                        .font(design.font(13, weight: .semibold))
                        .tint(design.studio)
                }

                // Device Guardrail + 6 Standard Sliders
                settingsCard("📱 Cihaza Göre Güvenli Ölçüler") {
                    Picker("Cihaz Modeli", selection: $design.config.deviceGuardrail) {
                        ForEach(DeviceGuardrail.allCases) { d in
                            Text(d.rawValue).tag(d)
                        }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: design.config.deviceGuardrail) { _ in design.clampToDeviceLimits() }

                    sliderItem("Kart Köşe Yuvarlağı", value: $design.config.cardCornerRadius, range: lim.radiusRange)
                    sliderItem("Satır İç Boşluk", value: $design.config.rowPadding, range: lim.padRange)
                    sliderItem("Satırlar Arası Mesafe", value: $design.config.rowSpacing, range: lim.gapRange)
                    sliderItem("Yazı Boyutu", value: $design.config.titleFontSize, range: lim.titleRange)
                    sliderItem("İkon Boyutu", value: $design.config.iconSize, range: lim.iconRange)
                    sliderItem("Oynatıcı Kapak Yuvarlağı", value: $design.config.playerArtRadius, range: lim.artRadiusRange)

                    Button("↺ Standart Değerlere Dön (24/6/6/13/20/42)") {
                        design.resetToUserStandards()
                    }
                    .font(design.font(12, weight: .bold))
                    .foregroundColor(design.cyan)
                    .buttonStyle(TactilePlainButtonStyle())
                }

                // 10 Free Legal Fonts
                settingsCard("🔤 Yazı Stili (10 Ücretsiz Yasal Font)") {
                    Picker("Yazı Stili", selection: $design.config.fontChoice) {
                        ForEach(AppFontChoice.allCases) { f in
                            Text("\(f.rawValue) — \(f.subtitle)").tag(f)
                        }
                    }
                    .pickerStyle(.menu)
                    .tint(design.studio)

                    Text("Karanlık Sükut · Şarkı, Öğle, Işık, Çığlık 123")
                        .font(design.font(14, weight: .semibold))
                        .foregroundColor(design.textPrimary)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(design.elevated))
                }

                // Visual Details
                settingsCard("👁️ Görünüm Detayları") {
                    Toggle("Satırda Paylaş (↑) İkonu", isOn: $design.config.showRowShare).font(design.font(12.5)).tint(design.studio)
                    Toggle("Satırda Kalp İkonu", isOn: $design.config.showRowHeart).font(design.font(12.5)).tint(design.studio)
                    Toggle("Satırda Menü (⋯) İkonu", isOn: $design.config.showRowMenu).font(design.font(12.5)).tint(design.studio)
                    Toggle("Alt Oynatıcı Tam Genişlik", isOn: $design.config.dockedMiniPlayer).font(design.font(12.5)).tint(design.studio)
                    Toggle("Kart Gölgesi", isOn: $design.config.cardShadow).font(design.font(12.5)).tint(design.studio)
                    Toggle("Oynatıcı Ambiyans Parıltı", isOn: $design.config.playerAmbientGlow).font(design.font(12.5)).tint(design.studio)
                }

                // ProStudyoMod Folder Structure Info
                settingsCard("📁 iPhone'umda / ProStudyoMod Klasörleri") {
                    Text("• Şarkılar/ — Orijinal gelen şarkılar\n• Düzenleme/<ad-GGAAYY>/ — Gömülü sözlü ses + .lrc + .txt\n• Sözler/ — Orijinal söz dosyaları\n• Beat/ — Orijinal beat arşivi")
                        .font(design.font(11.5))
                        .foregroundColor(design.textSecondary)
                }
            }
            .padding(14)
        }
    }

    private var audioEQSettingsScroll: some View {
        ScrollView {
            VStack(spacing: 12) {
                settingsCard("🎚️ 5-Bant Ekolayzır (10 Hazır Profil)") {
                    Toggle("Ekolayzır Aktif", isOn: Binding(
                        get: { audioEngine.eqEnabled },
                        set: { audioEngine.toggleEQ($0) }
                    ))
                    .font(design.font(13, weight: .semibold))
                    .tint(design.accent)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(AudioEngine.eqPresetList) { preset in
                                Button {
                                    audioEngine.applyEQPreset(preset)
                                } label: {
                                    Text(preset.name)
                                        .font(design.font(11.5, weight: .bold))
                                        .foregroundColor(audioEngine.selectedPresetName == preset.name ? .white : design.textPrimary)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 6)
                                        .background(Capsule().fill(audioEngine.selectedPresetName == preset.name ? design.accent : design.elevated))
                                }
                                .buttonStyle(TactilePlainButtonStyle())
                            }
                        }
                    }

                    ForEach(0..<5, id: \.self) { idx in
                        HStack {
                            Text("\(Int(AudioEngine.eqFrequencies[idx]))Hz")
                                .font(design.font(11, weight: .bold))
                                .frame(width: 48, alignment: .leading)
                            Slider(
                                value: Binding(
                                    get: { Double(audioEngine.eqGains[idx]) },
                                    set: { audioEngine.setEQBand(index: idx, gain: Float($0)) }
                                ),
                                in: -12...12,
                                step: 1
                            )
                            .tint(design.accent)
                            Text("\(Int(audioEngine.eqGains[idx])) dB")
                                .font(design.font(11, weight: .bold))
                                .foregroundColor(design.studio)
                                .frame(width: 44, alignment: .trailing)
                        }
                    }
                }

                settingsCard("⏱️ Hız & Uyku Zamanlayıcısı") {
                    HStack {
                        Text("Çalma Hızı").font(design.font(12.5, weight: .semibold))
                        Spacer()
                        Text(String(format: "%.2fx", audioEngine.playbackRate)).font(design.font(12.5, weight: .bold)).foregroundColor(design.accent)
                    }
                    Slider(
                        value: Binding(
                            get: { Double(audioEngine.playbackRate) },
                            set: { audioEngine.setPlaybackRate(Float($0)) }
                        ),
                        in: 0.5...2.0,
                        step: 0.05
                    )
                    .tint(design.accent)

                    HStack(spacing: 8) {
                        ForEach([15, 30, 45], id: \.self) { mins in
                            Button("\(mins) dk") { audioEngine.startSleepTimer(minutes: mins) }
                                .font(design.font(12, weight: .bold))
                                .foregroundColor(design.textPrimary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(Capsule().fill(design.elevated))
                                .buttonStyle(TactilePlainButtonStyle())
                        }
                        if audioEngine.sleepTimerRemaining != nil {
                            Button("İptal") { audioEngine.cancelSleepTimer() }
                                .font(design.font(12, weight: .bold))
                                .foregroundColor(.red)
                                .buttonStyle(TactilePlainButtonStyle())
                        }
                    }
                }
            }
            .padding(14)
        }
    }

    private func settingsCard<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(design.font(13, weight: .bold))
                .foregroundColor(design.textPrimary)
            content()
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(design.surface))
    }

    private func sliderItem(_ label: String, value: Binding<Double>, range: ClosedRange<Double>) -> some View {
        VStack(spacing: 2) {
            HStack {
                Text(label).font(design.font(12)).foregroundColor(design.textPrimary)
                Spacer()
                Text("\(Int(round(value.wrappedValue))) px")
                    .font(design.font(12, weight: .bold))
                    .foregroundColor(design.studio)
            }
            Slider(value: value, in: range, step: 1).tint(design.accent)
        }
    }
}

// MARK: - AirPlay Native Output Route Picker

struct AudioRoutePickerButton: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let picker = AVRoutePickerView()
        picker.activeTintColor = UIColor(red: 0.96, green: 0.36, blue: 0.45, alpha: 1)
        picker.tintColor = UIColor.label
        picker.prioritizesVideoDevices = false
        return picker
    }
    func updateUIView(_ uiView: AVRoutePickerView, context: Context) {}
}

// MARK: - 6. WI-FI & QR Transfer Sheet

struct WifiTransferSheet: View {
    @ObservedObject var server: WifiTransferServer
    @EnvironmentObject var audioEngine: AudioEngine
    @EnvironmentObject var studioManager: StudioManager
    @EnvironmentObject var design: DesignStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Text("Aynı Wi-Fi ağındaki PC veya Samsung cihazdan QR kodu okutarak kayıpsız müzik, beat ve stüdyo notlarını çift yönlü aktarabilirsin.")
                    .font(design.font(12.5))
                    .foregroundColor(design.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)

                if server.isRunning, let qr = generateQR(from: server.serverURL) {
                    Image(uiImage: qr)
                        .interpolation(.none)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 180, height: 180)
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.white))

                    Text(server.serverURL)
                        .font(design.font(14, weight: .bold))
                        .foregroundColor(design.cyan)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(design.elevated))
                }

                Text(server.lastLog)
                    .font(design.font(11.5))
                    .foregroundColor(design.textSecondary)

                Button {
                    if server.isRunning {
                        server.stop()
                    } else {
                        server.start(audioEngine: audioEngine, studioManager: studioManager)
                    }
                } label: {
                    Text(server.isRunning ? "Sunucuyu Durdur" : "Wi-Fi Sunucusunu Başlat")
                        .font(design.font(14, weight: .bold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(server.isRunning ? design.accent : design.cyan))
                }
                .buttonStyle(TactilePlainButtonStyle())
                .padding(.horizontal)

                Spacer()
            }
            .padding(.top, 20)
            .background(design.bg.ignoresSafeArea())
            .navigationTitle("Kayıpsız Wi-Fi Transfer")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Kapat") { dismiss() }
                        .buttonStyle(TactilePlainButtonStyle())
                }
            }
            .onAppear {
                if !server.isRunning {
                    server.start(audioEngine: audioEngine, studioManager: studioManager)
                }
            }
        }
    }

    private func generateQR(from text: String) -> UIImage? {
        let context = CIContext()
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        guard let output = filter.outputImage,
              let cgImage = context.createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: cgImage)
    }
}
