import SwiftUI
import UIKit

struct ArtworkView: View {
    let track: Track
    var size: CGFloat = 52
    var cornerRadius: CGFloat = 10

    var body: some View {
        Group {
            if let localURL = track.resolvedLocalArtworkURL,
               let uiImage = UIImage(contentsOfFile: localURL.path) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
            } else if let remoteURL = track.artworkRemoteURL {
                AsyncImage(url: remoteURL) { phase in
                    switch phase {
                    case .success(let image):
                        image
                            .resizable()
                            .scaledToFill()
                    default:
                        placeholder
                    }
                }
            } else {
                placeholder
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .stroke(NaghamaTheme.border, lineWidth: 0.5)
        )
    }

    private var placeholder: some View {
        ZStack {
            NaghamaTheme.cardGradient(for: track.title + track.artist)
            Image(systemName: track.source == .streamURL ? "dot.radiowaves.left.and.right" : "music.note")
                .font(.system(size: max(16, size * 0.36), weight: .semibold))
                .foregroundColor(.white.opacity(0.9))
        }
    }
}

struct PlaylistArtworkView: View {
    let playlist: Playlist
    var size: CGFloat = 56
    var cornerRadius: CGFloat = 12

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(hex: playlist.accentHex),
                    Color(hex: playlist.accentHex).opacity(0.45)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Image(systemName: "music.note.list")
                .font(.system(size: max(18, size * 0.38), weight: .semibold))
                .foregroundColor(.white)
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .stroke(Color.white.opacity(0.12), lineWidth: 0.5)
        )
    }
}
