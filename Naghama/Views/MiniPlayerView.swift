import SwiftUI

struct MiniPlayerView: View {
    @EnvironmentObject private var player: AudioPlayerService
    let track: Track

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                ArtworkView(track: track, size: 44, cornerRadius: 9)

                VStack(alignment: .leading, spacing: 2) {
                    Text(track.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.white)
                        .lineLimit(1)
                    Text(track.artist)
                        .font(.caption)
                        .foregroundColor(NaghamaTheme.textSecondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                HStack(spacing: 6) {
                    Button {
                        player.togglePlayPause()
                    } label: {
                        if player.isBuffering {
                            ProgressView()
                                .tint(.white)
                                .frame(width: 34, height: 34)
                        } else {
                            Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                                .font(.system(size: 18, weight: .bold))
                                .foregroundColor(.white)
                                .frame(width: 34, height: 34)
                        }
                    }
                    .buttonStyle(.plain)

                    Button {
                        player.skipNext()
                    } label: {
                        Image(systemName: "forward.end.fill")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(NaghamaTheme.textSecondary)
                            .frame(width: 32, height: 34)
                    }
                    .buttonStyle(.plain)
                }
                .environment(\.layoutDirection, .leftToRight)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Rectangle()
                        .fill(Color.white.opacity(0.12))
                    Rectangle()
                        .fill(NaghamaTheme.accent)
                        .frame(width: geo.size.width * player.progress)
                }
            }
            .frame(height: 2.5)
            .environment(\.layoutDirection, .leftToRight)
        }
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(NaghamaTheme.elevated.opacity(0.75))
                )
        )
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.white.opacity(0.1), lineWidth: 0.7)
        )
        .shadow(color: .black.opacity(0.45), radius: 14, y: 6)
        .contentShape(Rectangle())
        .onTapGesture {
            player.isPlayerPresented = true
        }
    }
}
