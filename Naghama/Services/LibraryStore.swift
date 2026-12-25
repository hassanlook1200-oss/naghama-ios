import Foundation
import SwiftUI

@MainActor
final class LibraryStore: ObservableObject {
    @Published private(set) var savedTracks: [Track] = []
    @Published private(set) var favoriteTrackIDs: Set<String> = []
    @Published private(set) var playlists: [Playlist] = []
    @Published private(set) var recentlyPlayed: [Track] = []
    @Published var audiusAPIKey: String = "" {
        didSet { save() }
    }

    @Published var storageBytes: Int64 = 0
    @Published var isImporting: Bool = false
    @Published var toastMessage: String?

    private struct Snapshot: Codable {
        var savedTracks: [Track]
        var favoriteTrackIDs: [String]
        var playlists: [Playlist]
        var recentlyPlayed: [Track]
        var audiusAPIKey: String
    }

    private var persistenceURL: URL {
        LocalMusicService.documentsDirectoryURL.appendingPathComponent("naghama_library.json")
    }

    init() {
        load()
        refreshStorageSize()
    }

    var localTracks: [Track] {
        savedTracks.filter { $0.source == .local }
    }

    var streamTracks: [Track] {
        savedTracks.filter { $0.source == .streamURL }
    }

    var favoriteTracks: [Track] {
        savedTracks.filter { favoriteTrackIDs.contains($0.id) }
    }

    func isFavorite(_ track: Track) -> Bool {
        favoriteTrackIDs.contains(track.id)
    }

    func toggleFavorite(_ track: Track) {
        if favoriteTrackIDs.contains(track.id) {
            favoriteTrackIDs.remove(track.id)
            showToast("تمت الإزالة من المفضلة")
        } else {
            ensureTrackSaved(track)
            favoriteTrackIDs.insert(track.id)
            showToast("أُضيفت إلى المفضلة")
        }
        save()
    }

    func ensureTrackSaved(_ track: Track) {
        if let index = savedTracks.firstIndex(where: { $0.id == track.id }) {
            savedTracks[index] = track
        } else {
            savedTracks.insert(track, at: 0)
        }
    }

    func addTracks(_ tracks: [Track]) {
        guard !tracks.isEmpty else { return }
        for track in tracks.reversed() {
            ensureTrackSaved(track)
        }
        save()
        refreshStorageSize()
    }

    func addCustomStream(title: String, artist: String, urlString: String) -> Track? {
        let trimmedURL = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmedURL),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https" else {
            showToast("أدخل رابط صوت صحيح يبدأ بـ https://")
            return nil
        }
        let finalTitle = title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? (url.deletingPathExtension().lastPathComponent.isEmpty ? "بث مباشر" : url.deletingPathExtension().lastPathComponent)
            : title.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalArtist = artist.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "رابط صوت"
            : artist.trimmingCharacters(in: .whitespacesAndNewlines)

        let track = Track(
            title: finalTitle,
            artist: finalArtist,
            source: .streamURL,
            streamURLString: trimmedURL
        )
        savedTracks.insert(track, at: 0)
        save()
        showToast("تمت إضافة الرابط إلى المكتبة")
        return track
    }

    func deleteTrack(_ track: Track) {
        if track.isLocal {
            LocalMusicService.deleteFiles(for: track)
        }
        savedTracks.removeAll { $0.id == track.id }
        favoriteTrackIDs.remove(track.id)
        recentlyPlayed.removeAll { $0.id == track.id }
        for i in playlists.indices {
            playlists[i].trackIDs.removeAll { $0 == track.id }
        }
        save()
        refreshStorageSize()
        showToast("تم حذف المقطع")
    }

    func recordPlayed(_ track: Track) {
        recentlyPlayed.removeAll { $0.id == track.id }
        recentlyPlayed.insert(track, at: 0)
        if recentlyPlayed.count > 20 {
            recentlyPlayed = Array(recentlyPlayed.prefix(20))
        }
        save()
    }

    @discardableResult
    func createPlaylist(name: String, descriptionText: String = "") -> Playlist? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let playlist = Playlist(
            name: trimmed,
            descriptionText: descriptionText.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        playlists.insert(playlist, at: 0)
        save()
        showToast("تم إنشاء قائمة \"\(trimmed)\"")
        return playlist
    }

    func deletePlaylist(_ playlist: Playlist) {
        playlists.removeAll { $0.id == playlist.id }
        save()
        showToast("تم حذف القائمة")
    }

    func addTrack(_ track: Track, to playlist: Playlist) {
        ensureTrackSaved(track)
        guard let index = playlists.firstIndex(where: { $0.id == playlist.id }) else { return }
        if !playlists[index].trackIDs.contains(track.id) {
            playlists[index].trackIDs.append(track.id)
            save()
            showToast("أُضيفت إلى \"\(playlist.name)\"")
        } else {
            showToast("موجودة بالفعل في القائمة")
        }
    }

    func removeTrack(id trackID: String, from playlist: Playlist) {
        guard let index = playlists.firstIndex(where: { $0.id == playlist.id }) else { return }
        playlists[index].trackIDs.removeAll { $0 == trackID }
        save()
    }

    func tracks(for playlist: Playlist) -> [Track] {
        let lookup = Dictionary(uniqueKeysWithValues: savedTracks.map { ($0.id, $0) })
        return playlist.trackIDs.compactMap { lookup[$0] }
    }

    func importFiles(from urls: [URL]) async {
        isImporting = true
        let imported = await LocalMusicService.importAudioFiles(from: urls)
        isImporting = false
        if !imported.isEmpty {
            addTracks(imported)
            showToast("تم استيراد \(imported.count) مقطع")
        } else {
            showToast("لم يتم استيراد أي ملف صوتي صالح")
        }
    }

    func scanSharedFolder() async {
        let existing = Set(savedTracks.compactMap(\.localFileName))
        let discovered = await LocalMusicService.scanDocumentsForNewTracks(existingFileNames: existing)
        if !discovered.isEmpty {
            addTracks(discovered)
            showToast("تم العثور على \(discovered.count) مقطع جديد")
        } else {
            showToast("لا توجد ملفات جديدة في المجلد")
        }
    }

    func refreshStorageSize() {
        storageBytes = LocalMusicService.totalStorageBytes()
    }

    func showToast(_ message: String) {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
            toastMessage = message
        }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 2_300_000_000)
            if toastMessage == message {
                withAnimation(.easeOut(duration: 0.25)) {
                    toastMessage = nil
                }
            }
        }
    }

    private func load() {
        guard let data = try? Data(contentsOf: persistenceURL),
              let snapshot = try? JSONDecoder().decode(Snapshot.self, from: data) else {
            return
        }
        savedTracks = snapshot.savedTracks
        favoriteTrackIDs = Set(snapshot.favoriteTrackIDs)
        playlists = snapshot.playlists
        recentlyPlayed = snapshot.recentlyPlayed
        audiusAPIKey = snapshot.audiusAPIKey
    }

    private func save() {
        let snapshot = Snapshot(
            savedTracks: savedTracks,
            favoriteTrackIDs: Array(favoriteTrackIDs),
            playlists: playlists,
            recentlyPlayed: recentlyPlayed,
            audiusAPIKey: audiusAPIKey
        )
        if let data = try? JSONEncoder().encode(snapshot) {
            try? data.write(to: persistenceURL, options: .atomic)
        }
    }
}
