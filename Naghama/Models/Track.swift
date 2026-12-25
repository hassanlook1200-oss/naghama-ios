import Foundation

enum TrackSource: String, Codable, Equatable, Hashable {
    case local
    case audius
    case streamURL

    var arabicLabel: String {
        switch self {
        case .local:
            return "ملف محلي"
        case .audius:
            return "Audius"
        case .streamURL:
            return "بث مباشر"
        }
    }
}

struct Track: Identifiable, Codable, Equatable, Hashable {
    let id: String
    var title: String
    var artist: String
    var album: String
    var duration: TimeInterval
    var source: TrackSource
    /// For local files, stores the filename inside Documents/Music/ so paths survive app updates.
    var localFileName: String?
    /// For Audius or direct streams.
    var streamURLString: String?
    /// Optional remote artwork URL string.
    var artworkURLString: String?
    /// Optional cached local artwork filename inside Documents/Artwork/.
    var localArtworkFileName: String?
    /// Optional external page URL (e.g., Audius permalink).
    var permalinkURLString: String?
    /// Optional Audius track ID used to resolve fresh stream URLs if needed.
    var remoteID: String?
    var genre: String?
    var addedAt: Date

    init(
        id: String = UUID().uuidString,
        title: String,
        artist: String = "فنان غير معروف",
        album: String = "",
        duration: TimeInterval = 0,
        source: TrackSource,
        localFileName: String? = nil,
        streamURLString: String? = nil,
        artworkURLString: String? = nil,
        localArtworkFileName: String? = nil,
        permalinkURLString: String? = nil,
        remoteID: String? = nil,
        genre: String? = nil,
        addedAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.artist = artist
        self.album = album
        self.duration = duration
        self.source = source
        self.localFileName = localFileName
        self.streamURLString = streamURLString
        self.artworkURLString = artworkURLString
        self.localArtworkFileName = localArtworkFileName
        self.permalinkURLString = permalinkURLString
        self.remoteID = remoteID
        self.genre = genre
        self.addedAt = addedAt
    }

    var isLocal: Bool {
        source == .local
    }

    var resolvedLocalFileURL: URL? {
        guard let fileName = localFileName else { return nil }
        return LocalMusicService.musicDirectoryURL.appendingPathComponent(fileName)
    }

    var resolvedLocalArtworkURL: URL? {
        guard let fileName = localArtworkFileName else { return nil }
        return LocalMusicService.artworkDirectoryURL.appendingPathComponent(fileName)
    }

    var artworkRemoteURL: URL? {
        guard let artworkURLString, let url = URL(string: artworkURLString) else { return nil }
        return url
    }

    var playbackURL: URL? {
        switch source {
        case .local:
            return resolvedLocalFileURL
        case .audius, .streamURL:
            guard let streamURLString, let url = URL(string: streamURLString) else { return nil }
            return url
        }
    }

    var subtitle: String {
        if !album.isEmpty && album != title {
            return "\(artist) • \(album)"
        }
        return artist
    }
}
