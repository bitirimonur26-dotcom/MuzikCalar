import SwiftUI
import UIKit

// MARK: - Shared Icon / Color / Pattern Customizer Sheet (for Listeler & Stüdyo Not)

struct AppearanceCustomizerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var design: DesignStore

    let heading: String
    @State var titleText: String
    @State var selectedIcon: String
    @State var selectedColorHex: String
    @State var selectedPattern: CardPatternStyle
    let onSave: (String, String, String, String) -> Void

    private let icons = ["🎧","🎙️","⭐","🔥","🌙","✍️","🎹","🎸","💿","🏕️","🌊","⚡"]
    private let colors = ["#F55C73","#FAAE3D","#38CCEB","#22C55E","#A855F7","#3B82F6","#EC4899","#F97316"]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 14) {
                        CustomBadgeArtView(
                            emoji: selectedIcon,
                            colorHex: selectedColorHex,
                            pattern: selectedPattern,
                            size: 56,
                            cornerRadius: 18
                        )
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Canlı Önizleme")
                                .font(design.font(11, weight: .bold))
                                .foregroundColor(design.textSecondary)
                            Text(titleText.isEmpty ? "Başlıksız" : titleText)
                                .font(design.font(16, weight: .bold))
                                .foregroundColor(design.textPrimary)
                        }
                        Spacer()
                    }
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(design.surface))

                    TextField("Başlık...", text: $titleText)
                        .font(design.font(14, weight: .semibold))
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(design.surface))
                        .foregroundColor(design.textPrimary)

                    VStack(alignment: .leading, spacing: 8) {
                        Text("İKON SEÇ")
                            .font(design.font(11, weight: .bold))
                            .foregroundColor(design.textSecondary)
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 6), spacing: 8) {
                            ForEach(icons, id: \.self) { ic in
                                Button {
                                    selectedIcon = ic
                                } label: {
                                    Text(ic)
                                        .font(.system(size: 22))
                                        .frame(maxWidth: .infinity, minHeight: 42)
                                        .background(
                                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                .fill(selectedIcon == ic ? design.studio.opacity(0.24) : design.surface)
                                        )
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                .stroke(selectedIcon == ic ? design.studio : design.border, lineWidth: 1.5)
                                        )
                                }
                                .buttonStyle(TactilePlainButtonStyle())
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("RENK SEÇ")
                            .font(design.font(11, weight: .bold))
                            .foregroundColor(design.textSecondary)
                        HStack(spacing: 10) {
                            ForEach(colors, id: \.self) { hex in
                                Button {
                                    selectedColorHex = hex
                                } label: {
                                    Circle()
                                        .fill(Color(hex: hex))
                                        .frame(width: 32, height: 32)
                                        .overlay(
                                            Circle()
                                                .stroke(Color.white, lineWidth: selectedColorHex == hex ? 3 : 0)
                                        )
                                }
                                .buttonStyle(TactilePlainButtonStyle())
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("DESEN SEÇ")
                            .font(design.font(11, weight: .bold))
                            .foregroundColor(design.textSecondary)
                        HStack(spacing: 8) {
                            ForEach(CardPatternStyle.allCases) { pat in
                                Button {
                                    selectedPattern = pat
                                } label: {
                                    Text(pat.rawValue)
                                        .font(design.font(12, weight: .bold))
                                        .foregroundColor(selectedPattern == pat ? .black : design.textPrimary)
                                        .padding(.horizontal, 11)
                                        .padding(.vertical, 8)
                                        .background(
                                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                                .fill(selectedPattern == pat ? design.studio : design.surface)
                                        )
                                }
                                .buttonStyle(TactilePlainButtonStyle())
                            }
                        }
                    }

                    Button {
                        onSave(titleText, selectedIcon, selectedColorHex, selectedPattern.rawValue)
                        dismiss()
                    } label: {
                        Text("✓ Kaydet")
                            .font(design.font(15, weight: .bold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(
                                LinearGradient(colors: [design.accent, design.studio], startPoint: .leading, endPoint: .trailing)
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(TactilePlainButtonStyle())
                }
                .padding(16)
            }
            .background(design.bg.ignoresSafeArea())
            .navigationTitle(heading)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Vazgeç") { dismiss() }
                        .buttonStyle(TactilePlainButtonStyle())
                }
            }
        }
    }
}

// MARK: - Read-Only Studio Note Preview Sheet (Ön İzleme -> Düzenle ile StüdyoMod)

struct StudioNotePreviewSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var design: DesignStore
    @EnvironmentObject var studioManager: StudioManager
    @EnvironmentObject var audioEngine: AudioEngine

    let note: StudioNote
    let onOpenStudioMod: () -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 12) {
                        CustomBadgeArtView(
                            emoji: note.icon,
                            colorHex: note.colorHex,
                            pattern: CardPatternStyle(rawValue: note.patternRaw) ?? .gradient,
                            size: 50,
                            cornerRadius: 16
                        )
                        VStack(alignment: .leading, spacing: 3) {
                            Text(note.title)
                                .font(design.font(16, weight: .bold))
                                .foregroundColor(design.textPrimary)
                            HStack(spacing: 8) {
                                if let bpm = note.bpm {
                                    Text("\(bpm) BPM")
                                        .font(design.font(11, weight: .bold))
                                        .foregroundColor(design.studio)
                                }
                                if !note.musicalKey.isEmpty {
                                    Text("Ton: \(note.musicalKey)")
                                        .font(design.font(11, weight: .bold))
                                        .foregroundColor(design.cyan)
                                }
                                Text("Salt Okunur Özet")
                                    .font(design.font(11))
                                    .foregroundColor(design.textSecondary)
                            }
                        }
                        Spacer()
                    }
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(design.surface))

                    // Lyrics Preview
                    VStack(alignment: .leading, spacing: 8) {
                        Text("📝 SÖZLER & ZAMAN DAMGALARI")
                            .font(design.font(11, weight: .bold))
                            .foregroundColor(design.textSecondary)
                        Text(note.content.isEmpty ? "Henüz söz eklenmemiş." : note.content)
                            .font(design.font(13.5))
                            .foregroundColor(design.textPrimary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(14)
                            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(design.surface))
                    }

                    // Voice Takes Preview
                    VStack(alignment: .leading, spacing: 8) {
                        Text("🎙️ SES TASLAKLARI (\(note.takes.count))")
                            .font(design.font(11, weight: .bold))
                            .foregroundColor(design.textSecondary)
                        if note.takes.isEmpty {
                            Text("Kayıtlı ses taslağı yok.")
                                .font(design.font(12.5))
                                .foregroundColor(design.textSecondary)
                                .padding(12)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(design.surface))
                        } else {
                            ForEach(note.takes) { take in
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(take.title)
                                            .font(design.font(13, weight: .bold))
                                            .foregroundColor(design.textPrimary)
                                        Text(AudioEngine.formatTime(take.duration))
                                            .font(design.font(11))
                                            .foregroundColor(design.textSecondary)
                                    }
                                    Spacer()
                                    Button {
                                        studioManager.togglePlayTake(take, audioEngine: audioEngine)
                                    } label: {
                                        Image(systemName: studioManager.playingTakeId == take.id ? "stop.circle.fill" : "play.circle.fill")
                                            .font(.system(size: 26))
                                            .foregroundColor(design.studio)
                                    }
                                    .buttonStyle(TactilePlainButtonStyle())
                                }
                                .padding(12)
                                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(design.surface))
                            }
                        }
                    }

                    // Warnings Preview
                    VStack(alignment: .leading, spacing: 8) {
                        Text("⚠️ UYARILAR & HATIRLATMALAR (\(note.warnings.count))")
                            .font(design.font(11, weight: .bold))
                            .foregroundColor(design.textSecondary)
                        if note.warnings.isEmpty {
                            Text("Kayıtlı uyarı yok.")
                                .font(design.font(12.5))
                                .foregroundColor(design.textSecondary)
                                .padding(12)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(design.surface))
                        } else {
                            ForEach(note.warnings, id: \.self) { warn in
                                HStack(spacing: 8) {
                                    Image(systemName: "exclamationmark.triangle.fill")
                                        .foregroundColor(design.accent)
                                    Text(warn)
                                        .font(design.font(12.5))
                                        .foregroundColor(design.textPrimary)
                                }
                                .padding(12)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(design.accent.opacity(0.14)))
                            }
                        }
                    }
                }
                .padding(16)
            }
            .background(design.bg.ignoresSafeArea())
            .navigationTitle("Not Ön İzleme")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Kapat") { dismiss() }
                        .buttonStyle(TactilePlainButtonStyle())
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        dismiss()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                            onOpenStudioMod()
                        }
                    } label: {
                        Text("✏️ Düzenle")
                            .font(design.font(13, weight: .bold))
                            .foregroundColor(.black)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(design.studio))
                    }
                    .buttonStyle(TactilePlainButtonStyle())
                }
            }
        }
    }
}

// MARK: - Quick Capture Sheet (Anlık Stüdyo Notu — Şarkı Durmadan)

struct QuickCaptureSheet: View {
    @EnvironmentObject var audioEngine: AudioEngine
    @EnvironmentObject var studioManager: StudioManager
    @EnvironmentObject var design: DesignStore
    @Environment(\.dismiss) private var dismiss

    @State private var capturedTime: TimeInterval = 0
    @State private var mode: Int = 0
    @State private var selectedTag: String? = "[Verse]"
    @State private var noteText: String = ""
    @FocusState private var isFocused: Bool

    private let tags = ["[Intro]", "[Verse]", "[Nakarat]", "[Köprü]", "[Uyarı]"]

    var body: some View {
        NavigationStack {
            VStack(spacing: 14) {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(audioEngine.currentSong?.title ?? "Genel Karalama")
                            .font(design.font(14, weight: .bold))
                            .foregroundColor(design.textPrimary)
                            .lineLimit(1)
                        Text("⏱ Kilitli Süre: \(AudioEngine.formatTime(capturedTime))")
                            .font(design.font(11.5, weight: .bold))
                            .foregroundColor(design.studio)
                    }
                    Spacer()
                    Button { audioEngine.skip(by: -5) } label: {
                        Text("-5s")
                            .font(design.font(12, weight: .bold))
                            .foregroundColor(design.textPrimary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .liquidAqua(enabled: design.config.liquidAquaEnabled, tint: design.studio, baseSurface: design.elevated, radius: 10)
                    }
                    .buttonStyle(TactilePlainButtonStyle())

                    Button { audioEngine.togglePlayPause() } label: {
                        Image(systemName: audioEngine.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.white)
                            .frame(width: 34, height: 34)
                            .liquidAqua(enabled: design.config.liquidAquaEnabled, tint: design.accent, baseSurface: design.accent, radius: 17, isActive: true)
                    }
                    .buttonStyle(TactilePlainButtonStyle())
                }
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(design.surface))

                Picker("Tür", selection: $mode) {
                    Text("Metin Notu").tag(0)
                    Text("Ses Kaydı").tag(1)
                }
                .pickerStyle(.segmented)

                if mode == 0 {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(tags, id: \.self) { tag in
                                Button {
                                    selectedTag = (selectedTag == tag) ? nil : tag
                                } label: {
                                    Text(tag)
                                        .font(design.font(12, weight: .bold))
                                        .foregroundColor(selectedTag == tag ? .black : design.textPrimary)
                                        .padding(.horizontal, 11)
                                        .padding(.vertical, 7)
                                        .background(Capsule().fill(selectedTag == tag ? design.studio : design.elevated))
                                }
                                .buttonStyle(TactilePlainButtonStyle())
                            }
                        }
                    }

                    TextEditor(text: $noteText)
                        .focused($isFocused)
                        .font(design.font(15))
                        .scrollContentBackground(.hidden)
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(design.surface))
                        .frame(minHeight: 150)

                    HStack {
                        Text("Türkçe Hece: \(StudioManager.turkishSyllableCount(for: noteText))")
                            .font(design.font(12, weight: .semibold))
                            .foregroundColor(design.textSecondary)
                        Spacer()
                        Button {
                            if selectedTag == "[Uyarı]", let song = audioEngine.currentSong {
                                let n = studioManager.findOrCreateNote(for: song)
                                studioManager.addWarning("[\(AudioEngine.formatTime(capturedTime))] \(noteText)", to: n.id)
                            } else {
                                studioManager.appendQuickText(for: audioEngine.currentSong, at: capturedTime, tag: selectedTag, text: noteText)
                            }
                            dismiss()
                        } label: {
                            Text("✓ Kaydet (\(AudioEngine.formatTime(capturedTime)))")
                                .font(design.font(13.5, weight: .bold))
                                .foregroundColor(.black)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 10)
                                .background(Capsule().fill(design.studio))
                        }
                        .buttonStyle(TactilePlainButtonStyle())
                        .disabled(noteText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                } else {
                    VStack(spacing: 18) {
                        Spacer()
                        Text("Beat çalarken tek dokunuşla mırıldan ve \(AudioEngine.formatTime(capturedTime)) anına kaydet.")
                            .font(design.font(13))
                            .foregroundColor(design.textSecondary)
                            .multilineTextAlignment(.center)
                        Button {
                            if studioManager.isRecording {
                                studioManager.stopRecording(audioEngine: audioEngine)
                                dismiss()
                            } else {
                                let target = audioEngine.currentSong.map { studioManager.findOrCreateNote(for: $0) }
                                    ?? studioManager.notes.first
                                    ?? studioManager.createNote(title: "Hızlı Ses Notu")
                                studioManager.startRecording(for: target.id, songTimestamp: capturedTime, audioEngine: audioEngine)
                            }
                        } label: {
                            ZStack {
                                Circle().fill(design.accent.opacity(0.24)).frame(width: 96, height: 96)
                                Circle().fill(design.accent).frame(width: 74, height: 74)
                                Image(systemName: studioManager.isRecording ? "stop.fill" : "mic.fill")
                                    .font(.system(size: 28, weight: .bold))
                                    .foregroundColor(.white)
                            }
                        }
                        .buttonStyle(TactilePlainButtonStyle())
                        Text(studioManager.isRecording ? "Kaydediliyor... \(AudioEngine.formatTime(studioManager.recordingDuration))" : "Kayda Başlamak İçin Dokun")
                            .font(design.font(13, weight: .bold))
                            .foregroundColor(design.studio)
                        Spacer()
                    }
                }
            }
            .padding(16)
            .background(design.bg.ignoresSafeArea())
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Anlık Stüdyo Notu")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Kapat") {
                        if studioManager.isRecording { studioManager.stopRecording(audioEngine: audioEngine) }
                        dismiss()
                    }
                    .buttonStyle(TactilePlainButtonStyle())
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Klavyeyi Kapat ✓") { isFocused = false }
                        .font(design.font(13, weight: .bold))
                        .foregroundColor(design.studio)
                }
            }
            .onAppear {
                capturedTime = audioEngine.currentTime
                if mode == 0 { isFocused = true }
            }
        }
    }
}

// MARK: - 3. STÜDYOMOD (Full Production + On-Device AI + Karaoke Vocal Reducer + Dual Export)

struct StudioNoteEditorView: View {
    @EnvironmentObject var studioManager: StudioManager
    @EnvironmentObject var audioEngine: AudioEngine
    @EnvironmentObject var design: DesignStore
    @Environment(\.dismiss) private var dismiss

    @State var note: StudioNote
    @State private var aiResult: SongAIAnalysisResult? = nil
    @State private var isAnalyzingAI: Bool = false
    @State private var isTranscribingAI: Bool = false
    @State private var showSyllableMode: Bool = false
    @State private var showTeleprompter: Bool = false
    @State private var showBeatPicker: Bool = false
    @State private var showLyricsImportPicker: Bool = false
    @State private var newWarningText: String = ""
    @State private var isExportingBundle: Bool = false
    @State private var shareURL: URL? = nil
    @FocusState private var isEditorFocused: Bool

    private var linkedSong: Song? {
        guard let fn = note.linkedSongFileName else { return audioEngine.currentSong }
        return audioEngine.songs.first(where: { $0.fileName == fn }) ?? audioEngine.currentSong
    }

    private var flowReport: LyricFlowReport {
        StudioAIEngine.shared.analyzeTurkishLyrics(note.content)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                // Header Card + AI Analysis
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        TextField("Şarkı / Proje Başlığı", text: $note.title)
                            .font(design.font(17, weight: .bold))
                            .foregroundColor(design.textPrimary)
                            .onChange(of: note.title) { _ in studioManager.updateNote(note) }

                        Button {
                            runAudioAIAnalysis()
                        } label: {
                            HStack(spacing: 4) {
                                if isAnalyzingAI {
                                    ProgressView().scaleEffect(0.75)
                                } else {
                                    Image(systemName: "sparkles")
                                }
                                Text("AI Analiz")
                            }
                            .font(design.font(11.5, weight: .bold))
                            .foregroundColor(.black)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(design.cyan))
                        }
                        .buttonStyle(TactilePlainButtonStyle())
                    }

                    // 3 AI Metric Tiles
                    HStack(spacing: 8) {
                        aiMetricTile(value: note.bpm.map { "\($0) BPM" } ?? "—", label: "Tempo")
                        aiMetricTile(value: note.musicalKey.isEmpty ? "—" : note.musicalKey, label: "Ton")
                        aiMetricTile(value: "\(flowReport.avgSyllables) Hc · \(flowReport.rhymeScheme)", label: "Hece / Kafiye")
                    }

                    if let ai = aiResult {
                        Text("✓ Çevrimdışı AI: \(ai.bpm) BPM (%\(ai.confidencePercent)) · \(ai.lufsEstimate) · \(ai.moodLabel)")
                            .font(design.font(11, weight: .semibold))
                            .foregroundColor(design.cyan)
                    }

                    // Quick Action Strip: Beat, -5s, Play/Pause, Speech AI, Import Lyrics
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            Button {
                                if let s = linkedSong {
                                    if audioEngine.currentSong?.id == s.id { audioEngine.togglePlayPause() }
                                    else { audioEngine.playSong(s) }
                                }
                            } label: {
                                Label(audioEngine.isPlaying ? "Duraklat" : "Beat Çal", systemImage: audioEngine.isPlaying ? "pause.fill" : "play.fill")
                                    .font(design.font(11.5, weight: .bold))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 7)
                                    .background(Capsule().fill(design.accent))
                            }
                            .buttonStyle(TactilePlainButtonStyle())

                            Button { audioEngine.skip(by: -5) } label: {
                                Text("-5 sn")
                                    .font(design.font(11.5, weight: .bold))
                                    .foregroundColor(design.textPrimary)
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 7)
                                    .background(Capsule().fill(design.elevated))
                            }
                            .buttonStyle(TactilePlainButtonStyle())

                            Button {
                                if let bpm = studioManager.registerTempoTap() {
                                    note.bpm = bpm
                                    studioManager.updateNote(note)
                                }
                            } label: {
                                Text("🥁 Tap BPM")
                                    .font(design.font(11.5, weight: .bold))
                                    .foregroundColor(.black)
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 7)
                                    .background(Capsule().fill(design.studio))
                            }
                            .buttonStyle(TactilePlainButtonStyle())

                            Button { runOfflineSpeechTranscription() } label: {
                                HStack(spacing: 4) {
                                    if isTranscribingAI { ProgressView().scaleEffect(0.7) }
                                    Text("🎙️ Söz Dinle (AI)")
                                }
                                .font(design.font(11.5, weight: .bold))
                                .foregroundColor(design.textPrimary)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 7)
                                .background(Capsule().fill(design.elevated))
                            }
                            .buttonStyle(TactilePlainButtonStyle())

                            Button { showBeatPicker = true } label: {
                                Text("🎵 Beat Bağla")
                                    .font(design.font(11.5, weight: .bold))
                                    .foregroundColor(design.textPrimary)
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 7)
                                    .background(Capsule().fill(design.elevated))
                            }
                            .buttonStyle(TactilePlainButtonStyle())

                            Button { showLyricsImportPicker = true } label: {
                                Text("📄 Söz Çek")
                                    .font(design.font(11.5, weight: .bold))
                                    .foregroundColor(design.textPrimary)
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 7)
                                    .background(Capsule().fill(design.elevated))
                            }
                            .buttonStyle(TactilePlainButtonStyle())
                        }
                    }
                }
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(design.surface))

                // Live Karaoke / Vocal Reduction Card
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("🎤 Vokal Kısma (Karaoke Modu)")
                            .font(design.font(13, weight: .bold))
                            .foregroundColor(design.textPrimary)
                        Spacer()
                        Toggle("", isOn: Binding(
                            get: { audioEngine.vocalReductionAmount > 0.01 },
                            set: { audioEngine.setVocalReduction($0 ? 0.80 : 0.0) }
                        ))
                        .labelsHidden()
                        .tint(design.cyan)
                    }
                    HStack(spacing: 8) {
                        Text("Kısma:")
                            .font(design.font(11.5))
                            .foregroundColor(design.textSecondary)
                        Slider(
                            value: Binding(
                                get: { Double(audioEngine.vocalReductionAmount) },
                                set: { audioEngine.setVocalReduction(Float($0)) }
                            ),
                            in: 0...1
                        )
                        .tint(design.cyan)
                        Text("%\(Int(round(audioEngine.vocalReductionAmount * 100)))")
                            .font(design.font(12, weight: .bold))
                            .foregroundColor(design.cyan)
                            .frame(width: 40, alignment: .trailing)
                    }
                }
                .padding(13)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(design.cyan.opacity(0.10))
                        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(design.cyan.opacity(0.30), lineWidth: 1))
                )

                // Section Stamps + Rhyme Toggle
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 7) {
                        Button {
                            note.content += "\n[\(AudioEngine.formatTime(audioEngine.currentTime))] "
                            studioManager.updateNote(note)
                        } label: {
                            Text("⏱ \(AudioEngine.formatTime(audioEngine.currentTime))")
                                .font(design.font(11.5, weight: .bold))
                                .foregroundColor(.black)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(Capsule().fill(design.studio))
                        }
                        .buttonStyle(TactilePlainButtonStyle())

                        ForEach(["[Intro]", "[Verse 1]", "[Nakarat]", "[Köprü]", "[Outro]"], id: \.self) { tag in
                            Button {
                                note.content += (note.content.isEmpty ? "" : "\n") + "\(tag)\n"
                                studioManager.updateNote(note)
                            } label: {
                                Text(tag)
                                    .font(design.font(11.5, weight: .bold))
                                    .foregroundColor(design.textPrimary)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(Capsule().fill(design.elevated))
                            }
                            .buttonStyle(TactilePlainButtonStyle())
                        }
                    }
                }

                // Lyric Editor + Live Flow Coach
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Söz & Yapım Editörü")
                            .font(design.font(12, weight: .bold))
                            .foregroundColor(design.textSecondary)
                        Spacer()
                        Button { showSyllableMode.toggle() } label: {
                            Text(showSyllableMode ? "✏️ Editöre Dön" : "123 Hece / Kafiye")
                                .font(design.font(11.5, weight: .bold))
                                .foregroundColor(showSyllableMode ? .black : design.textPrimary)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(Capsule().fill(showSyllableMode ? design.studio : design.elevated))
                        }
                        .buttonStyle(TactilePlainButtonStyle())
                    }

                    if showSyllableMode {
                        TurkishSyllableRhymeView(text: note.content)
                    } else {
                        TextEditor(text: $note.content)
                            .focused($isEditorFocused)
                            .font(design.font(14.5))
                            .scrollContentBackground(.hidden)
                            .padding(12)
                            .frame(minHeight: 200)
                            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(design.surface))
                            .onChange(of: note.content) { _ in studioManager.updateNote(note) }
                    }

                    // Mini AI Flow & Rhyme Helper Bar
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(flowReport.flowHints, id: \.self) { hint in
                            Text("💡 \(hint)")
                                .font(design.font(11))
                                .foregroundColor(design.textSecondary)
                        }
                        if !flowReport.rhymeSuggestions.isEmpty {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 6) {
                                    Text("Kafiye:")
                                        .font(design.font(11, weight: .bold))
                                        .foregroundColor(design.studio)
                                    ForEach(flowReport.rhymeSuggestions, id: \.self) { word in
                                        Button {
                                            note.content += (note.content.hasSuffix(" ") || note.content.isEmpty ? "" : " ") + word
                                            studioManager.updateNote(note)
                                        } label: {
                                            Text(word)
                                                .font(design.font(11, weight: .semibold))
                                                .foregroundColor(design.textPrimary)
                                                .padding(.horizontal, 9)
                                                .padding(.vertical, 4)
                                                .background(Capsule().fill(design.elevated))
                                        }
                                        .buttonStyle(TactilePlainButtonStyle())
                                    }
                                }
                            }
                        }
                    }
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(design.surface))
                }

                // Voice Takes Card
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("🎙️ Sesli Taslaklar (\(note.takes.count))")
                            .font(design.font(13, weight: .bold))
                            .foregroundColor(design.textPrimary)
                        Spacer()
                        Button {
                            if studioManager.isRecording {
                                studioManager.stopRecording(audioEngine: audioEngine)
                                if let fresh = studioManager.notes.first(where: { $0.id == note.id }) { note = fresh }
                            } else {
                                studioManager.startRecording(for: note.id, songTimestamp: audioEngine.currentTime, audioEngine: audioEngine)
                            }
                        } label: {
                            Text(studioManager.isRecording ? "■ Durdur (\(AudioEngine.formatTime(studioManager.recordingDuration)))" : "● Ses Kaydet")
                                .font(design.font(12, weight: .bold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(Capsule().fill(design.accent))
                        }
                        .buttonStyle(TactilePlainButtonStyle())
                    }

                    ForEach(note.takes) { take in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(take.title)
                                    .font(design.font(12.5, weight: .bold))
                                    .foregroundColor(design.textPrimary)
                                Text(AudioEngine.formatTime(take.duration))
                                    .font(design.font(10.5))
                                    .foregroundColor(design.textSecondary)
                            }
                            Spacer()
                            Button {
                                studioManager.togglePlayTake(take, audioEngine: audioEngine)
                            } label: {
                                Image(systemName: studioManager.playingTakeId == take.id ? "stop.circle.fill" : "play.circle.fill")
                                    .font(.system(size: 24))
                                    .foregroundColor(design.studio)
                            }
                            .buttonStyle(TactilePlainButtonStyle())
                        }
                        .padding(10)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(design.elevated))
                    }
                }
                .padding(13)
                .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(design.surface))

                // Warnings Card
                VStack(alignment: .leading, spacing: 8) {
                    Text("⚠️ Stüdyo Uyarıları")
                        .font(design.font(13, weight: .bold))
                        .foregroundColor(design.textPrimary)
                    HStack {
                        TextField("Uyarı ekle (ör. 01:15 bası kıs)...", text: $newWarningText)
                            .font(design.font(12.5))
                            .padding(9)
                            .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(design.elevated))
                        Button {
                            let w = newWarningText.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !w.isEmpty else { return }
                            note.warnings.append(w)
                            studioManager.updateNote(note)
                            newWarningText = ""
                        } label: {
                            Image(systemName: "plus.circle.fill")
                                .font(.system(size: 26))
                                .foregroundColor(design.studio)
                        }
                        .buttonStyle(TactilePlainButtonStyle())
                    }
                    ForEach(note.warnings, id: \.self) { warn in
                        Text("• \(warn)")
                            .font(design.font(12))
                            .foregroundColor(design.textPrimary)
                    }
                }
                .padding(13)
                .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(design.surface))

                // Save & Export Bundle to ProStudyoMod/Düzenleme/<ad>-<GGAAYY>/ (Embedded ID3 USLT/©lyr + .lrc + .txt)
                Button {
                    exportToDuzenlemeBundle()
                } label: {
                    HStack(spacing: 8) {
                        if isExportingBundle {
                            ProgressView().tint(.white)
                        } else {
                            Image(systemName: "square.and.arrow.up.on.square.fill")
                        }
                        Text("Düzenlemeyi Kaydet & Dışa Aktar (Gömülü Söz + .lrc + .txt)")
                            .font(design.font(13, weight: .bold))
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(
                        LinearGradient(colors: [design.accent, design.studio], startPoint: .leading, endPoint: .trailing)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(TactilePlainButtonStyle())
                .disabled(isExportingBundle)
            }
            .padding(14)
            .padding(.bottom, 30)
        }
        .background(design.bg.ignoresSafeArea())
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("StüdyoMod")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button { showTeleprompter = true } label: {
                    Text("▶ Prova")
                        .font(design.font(12.5, weight: .bold))
                        .foregroundColor(design.studio)
                }
                .buttonStyle(TactilePlainButtonStyle())
            }
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Klavyeyi Kapat ✓") { isEditorFocused = false }
                    .font(design.font(13, weight: .bold))
                    .foregroundColor(design.studio)
            }
        }
        .fullScreenCover(isPresented: $showTeleprompter) {
            TeleprompterView(note: note)
        }
        .sheet(isPresented: $showBeatPicker) {
            BeatPickerSheet(note: $note)
        }
        .sheet(isPresented: $showLyricsImportPicker) {
            ExternalLyricsPickerSheet { imported in
                note.content = note.content.isEmpty ? imported : (note.content + "\n\n" + imported)
                studioManager.updateNote(note)
            }
        }
        .sheet(item: Binding(
            get: { shareURL.map { ExportURLItem(url: $0) } },
            set: { if $0 == nil { shareURL = nil } }
        )) { item in
            ShareSheet(items: [item.url])
        }
        .onDisappear {
            studioManager.updateNote(note)
        }
    }

    private func aiMetricTile(value: String, label: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(design.font(13, weight: .bold))
                .foregroundColor(design.studio)
                .lineLimit(1)
            Text(label)
                .font(design.font(10, weight: .semibold))
                .foregroundColor(design.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(design.elevated))
    }

    private func runAudioAIAnalysis() {
        guard let song = linkedSong else {
            studioManager.showStatus("Analiz için önce bir şarkı veya beat bağla")
            return
        }
        isAnalyzingAI = true
        StudioAIEngine.shared.analyzeAudio(url: song.fileURL) { result in
            isAnalyzingAI = false
            aiResult = result
            note.bpm = result.bpm
            if note.musicalKey.isEmpty { note.musicalKey = result.estimatedKey }
            for w in result.warnings where !note.warnings.contains(w) {
                note.warnings.append(w)
            }
            studioManager.updateNote(note)
            studioManager.showStatus("AI Analiz tamamlandı: \(result.bpm) BPM · \(result.estimatedKey)")
        }
    }

    private func runOfflineSpeechTranscription() {
        guard let song = linkedSong else {
            studioManager.showStatus("Söz dinlemek için önce bir şarkı bağla")
            return
        }
        isTranscribingAI = true
        StudioAIEngine.shared.transcribeTurkishLyrics(url: song.fileURL) { res in
            isTranscribingAI = false
            switch res {
            case .success(let text):
                note.content = note.content.isEmpty ? text : (note.content + "\n\n" + text)
                studioManager.updateNote(note)
                studioManager.showStatus("Sözler çevrimdışı çözümlendi ✓")
            case .failure(let err):
                studioManager.showStatus(err.localizedDescription)
            }
        }
    }

    private func exportToDuzenlemeBundle() {
        isExportingBundle = true
        studioManager.updateNote(note)
        ProStudyoFolderManager.shared.saveEditedSongBundle(
            songTitle: note.title,
            sourceAudioURL: linkedSong?.fileURL,
            lyricsText: note.content,
            warnings: note.warnings,
            voiceTakeURLs: note.takes.map { $0.fileURL }
        ) { result in
            isExportingBundle = false
            switch result {
            case .success(let exportedURL):
                studioManager.showStatus("Düzenleme kaydedildi: \(exportedURL.lastPathComponent)")
                shareURL = exportedURL
            case .failure(let err):
                studioManager.showStatus("Kayıt hatası: \(err.localizedDescription)")
            }
        }
    }
}

struct ExportURLItem: Identifiable {
    let id = UUID()
    let url: URL
}

// MARK: - Turkish Syllable & Rhyme View (Zero ViewBuilder loops!)

struct TurkishSyllableRhymeView: View {
    let text: String
    @EnvironmentObject var design: DesignStore

    private var lines: [String] {
        text.components(separatedBy: .newlines)
    }

    private var repeatedEndings: Set<String> {
        var counts: [String: Int] = [:]
        for line in lines {
            if let end = StudioManager.rhymeEnding(for: line) {
                counts[end, default: 0] += 1
            }
        }
        return Set(counts.filter { $0.value >= 2 }.keys)
    }

    var body: some View {
        let repeats = repeatedEndings
        VStack(alignment: .leading, spacing: 6) {
            ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                let syl = StudioManager.turkishSyllableCount(for: line)
                let end = StudioManager.rhymeEnding(for: line)
                let isRhyming = end.map { repeats.contains($0) } ?? false
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(syl > 0 ? "\(syl)" : "·")
                        .font(design.font(11.5, weight: .bold))
                        .foregroundColor(design.studio)
                        .frame(width: 24, alignment: .trailing)
                    Text(line.isEmpty ? " " : line)
                        .font(design.font(13.5, weight: isRhyming ? .semibold : .regular))
                        .foregroundColor(isRhyming ? design.cyan : design.textPrimary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(design.surface))
    }
}

// MARK: - Beat Picker Sheet (ProStudyoMod/Beat + Library)

struct BeatPickerSheet: View {
    @EnvironmentObject var audioEngine: AudioEngine
    @EnvironmentObject var studioManager: StudioManager
    @EnvironmentObject var design: DesignStore
    @Environment(\.dismiss) private var dismiss
    @Binding var note: StudioNote

    var body: some View {
        NavigationStack {
            List {
                ForEach(audioEngine.songs) { song in
                    Button {
                        note.linkedSongFileName = song.fileName
                        note.linkedSongTitle = song.title
                        studioManager.updateNote(note)
                        audioEngine.playSong(song)
                        dismiss()
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(song.title)
                                    .font(design.font(14, weight: .bold))
                                    .foregroundColor(design.textPrimary)
                                Text("\(song.artist) · \(song.folderCategory)")
                                    .font(design.font(11.5))
                                    .foregroundColor(design.textSecondary)
                            }
                            Spacer()
                            if note.linkedSongFileName == song.fileName {
                                Image(systemName: "checkmark.circle.fill").foregroundColor(design.studio)
                            }
                        }
                    }
                    .buttonStyle(TactilePlainButtonStyle())
                }
            }
            .navigationTitle("Beat / Parça Bağla")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Kapat") { dismiss() }
                }
            }
        }
    }
}

// MARK: - External Lyrics Picker (ProStudyoMod/Sözler/)

struct ExternalLyricsPickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var design: DesignStore
    let onSelectText: (String) -> Void

    private var files: [URL] {
        ProStudyoFolderManager.shared.availableExternalLyrics()
    }

    var body: some View {
        NavigationStack {
            List {
                if files.isEmpty {
                    Text("ProStudyoMod/Sözler/ klasöründe henüz .txt veya .lrc dosyası yok.")
                        .font(design.font(13))
                        .foregroundColor(design.textSecondary)
                } else {
                    ForEach(files, id: \.path) { url in
                        Button {
                            if let content = try? String(contentsOf: url, encoding: .utf8) {
                                onSelectText(content)
                            }
                            dismiss()
                        } label: {
                            Label(url.lastPathComponent, systemImage: "doc.text")
                                .font(design.font(14, weight: .semibold))
                                .foregroundColor(design.textPrimary)
                        }
                        .buttonStyle(TactilePlainButtonStyle())
                    }
                }
            }
            .navigationTitle("Sözler Klasörü")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Kapat") { dismiss() }
                }
            }
        }
    }
}

// MARK: - Teleprompter / Prova View

struct TeleprompterView: View {
    @EnvironmentObject var audioEngine: AudioEngine
    @EnvironmentObject var design: DesignStore
    @Environment(\.dismiss) private var dismiss
    let note: StudioNote
    @State private var fontSize: CGFloat = 22

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button("✕ Çık") { dismiss() }
                    .font(design.font(14, weight: .bold))
                    .foregroundColor(design.studio)
                    .buttonStyle(TactilePlainButtonStyle())
                Spacer()
                Text("Prova / Teleprompter")
                    .font(design.font(14, weight: .bold))
                    .foregroundColor(.white)
                Spacer()
                Text("Ekran Açık")
                    .font(design.font(11, weight: .bold))
                    .foregroundColor(.green)
            }
            .padding()

            ScrollView {
                Text(note.content.isEmpty ? "Henüz söz yok." : note.content)
                    .font(design.font(fontSize, weight: .bold))
                    .foregroundColor(.white)
                    .lineSpacing(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(20)
            }

            VStack(spacing: 10) {
                HStack(spacing: 16) {
                    Button("-10 sn") { audioEngine.skip(by: -10) }
                        .font(design.font(13, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(Color.white.opacity(0.14)))
                        .buttonStyle(TactilePlainButtonStyle())

                    Button(audioEngine.isPlaying ? "❚❚ Duraklat" : "▶ Beat Çal") { audioEngine.togglePlayPause() }
                        .font(design.font(13, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 9)
                        .background(Capsule().fill(design.accent))
                        .buttonStyle(TactilePlainButtonStyle())
                }
                HStack {
                    Text("Yazı").font(design.font(11)).foregroundColor(.gray)
                    Slider(value: $fontSize, in: 16...34).tint(design.studio)
                }
                .padding(.horizontal)
            }
            .padding(.vertical, 12)
            .background(Color.white.opacity(0.06))
        }
        .background(Color.black.ignoresSafeArea())
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }
}

// MARK: - ShareSheet Helper

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
