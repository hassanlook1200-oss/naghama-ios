import SwiftUI

struct TrackRowView: View {
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var player: AudioPlayerService

    let track: Track
    var onTap: () -> Void
    var onAddToPlaylist: (() -> Void)?
    var onDelete: (() -> Void)?

    private var isCurrent: Bool {
        player.currentTrack?.id == track.id
    }

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onTap) {
                HStack(spacing: 12) {
                    ZStack {
                        ArtworkView(track: track, size: 52, cornerRadius: 10)
                        if isCurrent {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(Color.black.opacity(0.55))
                                .frame(width: 52, height: 52)
                            Image(systemName: player.isPlaying ? "waveform" : "pause.fill")
                                .font(.system(size: 18, weight: .bold))
                                .foregroundColor(NaghamaTheme.accent)
                        }
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text(track.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(isCurrent ? NaghamaTheme.accent : NaghamaTheme.textPrimary)
                            .lineLimit(1)

                        HStack(spacing: 6) {
                            sourceBadge
                            Text(track.subtitle)
                                .font(.caption)
                                .foregroundColor(NaghamaTheme.textSecondary)
                                .lineLimit(1)
                        }
                    }

                    Spacer(minLength: 4)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if track.duration > 0 {
                Text(TimeFormatter.format(track.duration))
                    .font(.caption2.monospacedDigit())
                    .foregroundColor(NaghamaTheme.textMuted)
            }

            Button {
                library.toggleFavorite(track)
            } label: {
                Image(systemName: library.isFavorite(track) ? "heart.fill" : "heart")
                    .font(.system(size: 16))
                    .foregroundColor(library.isFavorite(track) ? NaghamaTheme.accent : NaghamaTheme.textMuted)
                    .frame(width: 30, height: 30)
            }
            .buttonStyle(.plain)

            Menu {
                Button {
                    player.playNextInQueue(track)
                    library.showToast("سيعمل التالي")
                } label: {
                    Label("تشغيل التالي", systemImage: "text.insert")
                }

                Button {
                    player.appendToQueue(track)
                    library.showToast("أُضيف لقائمة الانتظار")
                } label: {
                    Label("إضافة للانتظار", systemImage: "text.append")
                }

                if let onAddToPlaylist {
                    Button(action: onAddToPlaylist) {
                        Label("إضافة إلى قائمة تشغيل", systemImage: "plus.circle")
                    }
                }

                Button {
                    library.toggleFavorite(track)
                } label: {
                    Label(
                        library.isFavorite(track) ? "إزالة من المفضلة" : "إضافة للمفضلة",
                        systemImage: library.isFavorite(track) ? "heart.slash" : "heart"
                    )
                }

                if let onDelete {
                    Divider()
                    Button(role: .destructive, action: onDelete) {
                        Label("حذف", systemImage: "trash")
                    }
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(NaghamaTheme.textSecondary)
                    .rotationEffect(.degrees(90))
                    .frame(width: 28, height: 32)
                    .contentShape(Rectangle())
            }
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(isCurrent ? NaghamaTheme.elevated.opacity(0.85) : Color.clear)
        )
    }

    private var sourceBadge: some View {
        Text(track.source == .local ? "محلي" : (track.source == .audius ? "Audius" : "بث"))
            .font(.system(size: 9, weight: .bold))
            .foregroundColor(track.source == .local ? NaghamaTheme.accent : NaghamaTheme.accentSecondary)
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background(
                Capsule()
                    .fill((track.source == .local ? NaghamaTheme.accent : NaghamaTheme.accentSecondary).opacity(0.16))
            )
    }
}
