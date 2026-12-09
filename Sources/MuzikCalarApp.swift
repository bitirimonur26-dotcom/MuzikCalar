import SwiftUI

@main
struct MuzikCalarApp: App {
    @StateObject private var designStore = DesignStore()
    @StateObject private var audioEngine = AudioEngine()
    @StateObject private var studioManager = StudioManager()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(designStore)
                .environmentObject(audioEngine)
                .environmentObject(studioManager)
                .preferredColorScheme(designStore.preferredColorScheme)
                .onAppear {
                    ProStudyoFolderManager.shared.ensureFolderStructure()
                    audioEngine.refreshLibrary()
                }
                .onChange(of: scenePhase) { _ in
                    audioEngine.updateCurrentOutputRoute()
                    audioEngine.updateNowPlayingInfo()
                }
        }
    }
}
