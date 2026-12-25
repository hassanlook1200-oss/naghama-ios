import SwiftUI

struct NowPlayingView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var player: AudioPlayerService

    @State private var showQueue: Bool = false
    @State private var showAddToPlaylist: Bool = false
    @State private var sliderValue: Double = 0
    @State private var isDragging: Bool = false

    var body: some View {
        ZStack {
            backgroundGlow

            VStack(spacing: 0) {
                topBar
                    .padding(.horizontal, 20)
                    .padding(.top, 12)

                Spacer(minLength: 16)

                if let track = player.currentTrack {
                    artworkSection(track)
                        .padding(.horizontal, 30)

                    Spacer(minLength: 24)

                    trackInfoSection(track)
                        .padding(.horizontal, 24)

                    if let error = player.errorMessage {
                        Text(error)
                            .font(.caption)
                            .foregroundColor(.red.opacity(0.95))
                            .padding(.horizontal, 24)
                            .padding(.top, 8)
                    }

                    progressSection
                        .padding(.horizontal, 24)
                        .padding(.top, 18)

                    transportControls
                        .padding(.horizontal, 24)
                        .padding(.top, 16)

                    bottomUtilityBar(track)
                        .padding(.horizontal, 28)
                        .padding(.top, 22)
                        .padding(.bottom, 26)
                } else {
                    Text("لا يوجد مقطع قيد التشغيل")
                        .font(.headline)
                        .foregroundColor(NaghamaTheme.textSecondary)
                    Spacer()
                }
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
        .sheet(isPresented: $showQueue) {
            QueueView()
                .environmentObject(player)
                .environmentObject(library)
        }
        .sheet(isPresented: $showAddToPlaylist) {
            if let track = player.currentTrack {
                AddToPlaylistSheet(track: track)
                    .environmentObject(library)
            }
        }
        .onChange(of: player.currentTime) { newValue in
            if !isDragging {
                sliderValue = newValue
            }
        }
        .onAppear {
            sliderValue = player.currentTime
        }
    }

    private var backgroundGlow: some View {
        ZStack {
            NaghamaTheme.background.ignoresSafeArea()
            if let track = player.currentTrack {
                ArtworkView(track: track, size: 520, cornerRadius: 0)
                    .blur(radius: 90)
                    .opacity(0.32)
                    .ignoresSafeArea()
            }
            LinearGradient(
                colors: [
                    Color.black.opacity(0.25),
                    NaghamaTheme.background.opacity(0.85),
                    NaghamaTheme.background
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
        }
    }

    private var topBar: some View {
        HStack {
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.down")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(Color.white.opacity(0.1)))
            }

            Spacer()

            VStack(spacing: 2) {
                Text("يعمل الآن")
                    .font(.caption2.weight(.semibold))
                    .foregroundColor(NaghamaTheme.textSecondary)
                if let track = player.currentTrack {
                    Text(track.source.arabicLabel)
                        .font(.caption.weight(.bold))
                        .foregroundColor(NaghamaTheme.accent)
                }
            }

            Spacer()

            Button {
                showQueue = true
            } label: {
                Image(systemName: "list.bullet")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(Color.white.opacity(0.1)))
            }
        }
    }

    private func artworkSection(_ track: Track) -> some View {
        ArtworkView(track: track, size: min(UIScreen.main.bounds.width - 64, 340), cornerRadius: 24)
            .scaleEffect(player.isPlaying ? 1.0 : 0.92)
            .shadow(color: .black.opacity(0.55), radius: 28, y: 16)
            .animation(.spring(response: 0.45, dampingFraction: 0.78), value: player.isPlaying)
    }

    private func trackInfoSection(_ track: Track) -> some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text(track.title)
                    .font(.title2.weight(.bold))
                    .foregroundColor(.white)
                    .lineLimit(2)
                Text(track.subtitle)
                    .font(.subheadline)
                    .foregroundColor(NaghamaTheme.textSecondary)
                    .lineLimit(1)
            }

            Spacer()

            Button {
                library.toggleFavorite(track)
            } label: {
                Image(systemName: library.isFavorite(track) ? "heart.fill" : "heart")
                    .font(.system(size: 24))
                    .foregroundColor(library.isFavorite(track) ? NaghamaTheme.accent : .white.opacity(0.85))
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
        }
    }

    private var progressSection: some View {
        VStack(spacing: 8) {
            Slider(
                value: $sliderValue,
                in: 0...max(player.duration, 1),
                onEditingChanged: { editing in
                    isDragging = editing
                    if editing {
                        player.beginScrubbing()
                    } else {
                        player.endScrubbing(at: sliderValue)
                    }
                }
            )
            .tint(NaghamaTheme.accent)
            .onChange(of: sliderValue) { newValue in
                if isDragging {
                    player.updateScrubbingTime(newValue)
                }
            }

            HStack {
                Text(TimeFormatter.format(sliderValue))
                    .font(.caption.monospacedDigit())
                    .foregroundColor(NaghamaTheme.textSecondary)
                Spacer()
                Text(player.duration > 0 ? TimeFormatter.format(player.duration) : "--:--")
                    .font(.caption.monospacedDigit())
                    .foregroundColor(NaghamaTheme.textSecondary)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    private var transportControls: some View {
        HStack {
            Button {
                player.toggleShuffle()
            } label: {
                Image(systemName: "shuffle")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundColor(player.isShuffleEnabled ? NaghamaTheme.accent : NaghamaTheme.textSecondary)
                    .frame(width: 44, height: 44)
            }

            Spacer()

            Button {
                player.skipPrevious()
            } label: {
                Image(systemName: "backward.end.fill")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 52, height: 52)
            }

            Spacer()

            Button {
                player.togglePlayPause()
            } label: {
                ZStack {
                    Circle()
                        .fill(NaghamaTheme.accent)
                        .frame(width: 74, height: 74)
                        .shadow(color: NaghamaTheme.accent.opacity(0.45), radius: 18, y: 8)
                    if player.isBuffering {
                        ProgressView()
                            .tint(.black)
                            .scaleEffect(1.2)
                    } else {
                        Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 30, weight: .bold))
                            .foregroundColor(.black)
                            .offset(x: player.isPlaying ? 0 : 2)
                    }
                }
            }
            .buttonStyle(.plain)

            Spacer()

            Button {
                player.skipNext()
            } label: {
                Image(systemName: "forward.end.fill")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 52, height: 52)
            }

            Spacer()

            Button {
                player.cycleRepeatMode()
            } label: {
                Image(systemName: player.repeatMode.iconName)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundColor(player.repeatMode == .off ? NaghamaTheme.textSecondary : NaghamaTheme.accent)
                    .frame(width: 44, height: 44)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    private func bottomUtilityBar(_ track: Track) -> some View {
        HStack {
            Button {
                showAddToPlaylist = true
            } label: {
                Label("إضافة لقائمة", systemImage: "plus.circle")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(NaghamaTheme.textSecondary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(Color.white.opacity(0.08)))
            }

            Spacer()

            if let linkString = track.permalinkURLString, let url = URL(string: linkString) {
                Link(destination: url) {
                    Label("صفحة المقطع", systemImage: "arrow.up.right.square")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(NaghamaTheme.textSecondary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(Color.white.opacity(0.08)))
                }
            } else {
                Button {
                    showQueue = true
                } label: {
                    Label("الانتظار (\(player.queue.count))", systemImage: "music.note.list")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(NaghamaTheme.textSecondary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(Color.white.opacity(0.08)))
                }
            }
        }
    }
}
