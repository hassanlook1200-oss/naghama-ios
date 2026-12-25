import Foundation

struct Playlist: Identifiable, Codable, Equatable, Hashable {
    let id: String
    var name: String
    var descriptionText: String
    var trackIDs: [String]
    var createdAt: Date
    var accentHex: String

    static let paletteHexes: [String] = [
        "14B88A",
        "2B8CEE",
        "8B5CF6",
        "EC4899",
        "F59E0B",
        "EF4444",
        "06B6D4"
    ]

    init(
        id: String = UUID().uuidString,
        name: String,
        descriptionText: String = "",
        trackIDs: [String] = [],
        createdAt: Date = Date(),
        accentHex: String? = nil
    ) {
        self.id = id
        self.name = name
        self.descriptionText = descriptionText
        self.trackIDs = trackIDs
        self.createdAt = createdAt
        self.accentHex = accentHex ?? Playlist.paletteHexes.randomElement() ?? "14B88A"
    }
}
