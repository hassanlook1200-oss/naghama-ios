import SwiftUI

@main
struct NaghamaApp: App {
    @StateObject private var library = LibraryStore()
    @StateObject private var player = AudioPlayerService()

    var body: some Scene {
        WindowGroup {
            MainTabView()
                .environmentObject(library)
                .environmentObject(player)
                .environment(\.layoutDirection, .rightToLeft)
                .preferredColorScheme(.dark)
                .tint(NaghamaTheme.accent)
                .onAppear {
                    player.onTrackStarted = { track in
                        library.recordPlayed(track)
                    }
                    player.audiusAPIKeyProvider = {
                        library.audiusAPIKey
                    }
                    Task {
                        await library.scanSharedFolder()
                    }
                }
        }
    }
}
