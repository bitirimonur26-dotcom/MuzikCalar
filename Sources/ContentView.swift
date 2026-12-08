import SwiftUI

struct ContentView: View {
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "music.note.list")
                .font(.system(size: 64))
                .foregroundStyle(.pink)
            Text("Müzik Çalar")
                .font(.largeTitle.bold())
            Text("İlk kurulum başarılı!")
                .foregroundStyle(.secondary)
        }
        .padding()
    }
}