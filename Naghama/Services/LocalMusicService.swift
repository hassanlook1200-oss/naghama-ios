import AVFoundation
import CoreMedia
import Foundation
import UIKit

enum LocalMusicService {
    static let supportedExtensions: Set<String> = [
        "mp3", "m4a", "wav", "aac", "flac", "aiff", "aif", "caf", "alac", "ogg"
    ]

    static var documentsDirectoryURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    static var musicDirectoryURL: URL {
        let url = documentsDirectoryURL.appendingPathComponent("Music", isDirectory: true)
        ensureDirectoryExists(at: url)
        return url
    }

    static var artworkDirectoryURL: URL {
        let url = documentsDirectoryURL.appendingPathComponent("Artwork", isDirectory: true)
        ensureDirectoryExists(at: url)
        return url
    }

    private static func ensureDirectoryExists(at url: URL) {
        if !FileManager.default.fileExists(atPath: url.path) {
            try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        }
    }

    /// Imports audio files selected via SwiftUI `.fileImporter` (security-scoped URLs).
    static func importAudioFiles(from urls: [URL]) async -> [Track] {
        var imported: [Track] = []
        let fileManager = FileManager.default

        for url in urls {
            let needsStop = url.startAccessingSecurityScopedResource()
            defer {
                if needsStop {
                    url.stopAccessingSecurityScopedResource()
                }
            }

            let ext = url.pathExtension.lowercased()
            guard supportedExtensions.contains(ext) else { continue }

            let trackID = UUID().uuidString
            let sanitizedBase = sanitizeFileName(url.deletingPathExtension().lastPathComponent)
            let destFileName = "\(sanitizedBase)-\(trackID.prefix(6)).\(ext)"
            let destURL = musicDirectoryURL.appendingPathComponent(destFileName)

            do {
                if fileManager.fileExists(atPath: destURL.path) {
                    try fileManager.removeItem(at: destURL)
                }
                try fileManager.copyItem(at: url, to: destURL)
                let fallbackTitle = url.deletingPathExtension().lastPathComponent
                let track = await buildTrack(
                    id: trackID,
                    fileURL: destURL,
                    localFileName: destFileName,
                    fallbackTitle: fallbackTitle
                )
                imported.append(track)
            } catch {
                print("Naghama import error for \(url.lastPathComponent): \(error.localizedDescription)")
            }
        }
        return imported
    }

    /// Scans Documents/ root (files transferred via Windows Apple Devices/iTunes File Sharing)
    /// and Documents/Music/ for any unindexed audio files.
    static func scanDocumentsForNewTracks(existingFileNames: Set<String>) async -> [Track] {
        let fileManager = FileManager.default
        var discovered: [Track] = []

        // First move any audio files dropped directly in Documents/ into Documents/Music/
        if let rootItems = try? fileManager.contentsOfDirectory(
            at: documentsDirectoryURL,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) {
            for item in rootItems {
                let ext = item.pathExtension.lowercased()
                guard supportedExtensions.contains(ext) else { continue }
                let destURL = musicDirectoryURL.appendingPathComponent(item.lastPathComponent)
                var finalURL = destURL
                if fileManager.fileExists(atPath: destURL.path) {
                    let uniqueName = "\(sanitizeFileName(item.deletingPathExtension().lastPathComponent))-\(UUID().uuidString.prefix(6)).\(ext)"
                    finalURL = musicDirectoryURL.appendingPathComponent(uniqueName)
                }
                try? fileManager.moveItem(at: item, to: finalURL)
            }
        }

        // Index any new files in Documents/Music/
        if let musicItems = try? fileManager.contentsOfDirectory(
            at: musicDirectoryURL,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) {
            for item in musicItems {
                let ext = item.pathExtension.lowercased()
                let fileName = item.lastPathComponent
                guard supportedExtensions.contains(ext), !existingFileNames.contains(fileName) else {
                    continue
                }
                let fallbackTitle = item.deletingPathExtension().lastPathComponent
                let track = await buildTrack(
                    id: UUID().uuidString,
                    fileURL: item,
                    localFileName: fileName,
                    fallbackTitle: fallbackTitle
                )
                discovered.append(track)
            }
        }

        return discovered
    }

    static func deleteFiles(for track: Track) {
        let fm = FileManager.default
        if let fileURL = track.resolvedLocalFileURL, fm.fileExists(atPath: fileURL.path) {
            try? fm.removeItem(at: fileURL)
        }
        if let artURL = track.resolvedLocalArtworkURL, fm.fileExists(atPath: artURL.path) {
            try? fm.removeItem(at: artURL)
        }
    }

    static func totalStorageBytes() -> Int64 {
        directorySize(at: musicDirectoryURL) + directorySize(at: artworkDirectoryURL)
    }

    private static func directorySize(at url: URL) -> Int64 {
        let fm = FileManager.default
        guard let enumerator = fm.enumerator(
            at: url,
            includingPropertiesForKeys: [.fileSizeKey],
            options: [.skipsHiddenFiles]
        ) else {
            return 0
        }
        var total: Int64 = 0
        for case let fileURL as URL in enumerator {
            if let values = try? fileURL.resourceValues(forKeys: [.fileSizeKey]),
               let size = values.fileSize {
                total += Int64(size)
            }
        }
        return total
    }

    private static func buildTrack(
        id: String,
        fileURL: URL,
        localFileName: String,
        fallbackTitle: String
    ) async -> Track {
        let asset = AVURLAsset(url: fileURL)
        var title = fallbackTitle
        var artist = "فنان غير معروف"
        var album = ""
        var duration: TimeInterval = 0
        var artworkFileName: String?

        if let loadedDuration = try? await asset.load(.duration) {
            let seconds = CMTimeGetSeconds(loadedDuration)
            if seconds.isFinite && seconds > 0 {
                duration = seconds
            }
        }

        if let metadata = try? await asset.load(.commonMetadata) {
            for item in metadata {
                guard let key = item.commonKey else { continue }
                switch key {
                case .commonKeyTitle:
                    if let value = try? await item.load(.stringValue),
                       !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        title = value.trimmingCharacters(in: .whitespacesAndNewlines)
                    }
                case .commonKeyArtist:
                    if let value = try? await item.load(.stringValue),
                       !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        artist = value.trimmingCharacters(in: .whitespacesAndNewlines)
                    }
                case .commonKeyAlbumName:
                    if let value = try? await item.load(.stringValue),
                       !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        album = value.trimmingCharacters(in: .whitespacesAndNewlines)
                    }
                case .commonKeyArtwork:
                    if let data = try? await item.load(.dataValue),
                       let image = UIImage(data: data),
                       let jpegData = image.jpegData(compressionQuality: 0.82) {
                        let artName = "\(id).jpg"
                        let artURL = artworkDirectoryURL.appendingPathComponent(artName)
                        if (try? jpegData.write(to: artURL)) != nil {
                            artworkFileName = artName
                        }
                    }
                default:
                    break
                }
            }
        }

        return Track(
            id: id,
            title: title,
            artist: artist,
            album: album,
            duration: duration,
            source: .local,
            localFileName: localFileName,
            localArtworkFileName: artworkFileName
        )
    }

    private static func sanitizeFileName(_ raw: String) -> String {
        let invalid = CharacterSet(charactersIn: "/\\:?%*|\"<>")
        let cleaned = raw.components(separatedBy: invalid).joined(separator: "_")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.isEmpty {
            return "track"
        }
        return String(cleaned.prefix(48))
    }
}
