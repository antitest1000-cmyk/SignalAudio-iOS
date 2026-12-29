import SwiftUI

@main
@MainActor
struct SignalAudioApp: App {
    @StateObject private var music = MusicStore()
    @Environment(\.scenePhase) private var scenePhase
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(music)
                .preferredColorScheme(.dark)
                .tint(Theme.accent)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { music.save() }
        }
    }
}
