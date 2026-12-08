import SwiftUI

@main
struct MuzikCalarApp: App {
    @StateObject private var player = MusicPlayerManager()
    @AppStorage("appThemeMode") private var themeModeRaw: String = AppThemeMode.auto.rawValue

    var body: some Scene {
        WindowGroup {
            ContentView(player: player, themeModeRaw: $themeModeRaw)
                .preferredColorScheme(AppThemeMode(rawValue: themeModeRaw)?.colorScheme)
        }
    }
}