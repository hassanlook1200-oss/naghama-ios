import SwiftUI
import UniformTypeIdentifiers

struct HomeView: View {
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var player: AudioPlayerService

    var onOpenSearch: () -> Void
    var onOpenLibrary: () -> Void

    @State private var trendingTracks: [Track] = []
    @State private var isLoadingTrending: Bool = false
    @State private var trendingError: String?
    @State private var selectedTrackForPlaylist: Track?
    @State private var showImporter: Bool = false
    @State private var showAddURL: Bool = false

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        switch hour {
        case 5..<12: return "صباح الخير"
        case 12..<18: return "مساء النور"
        default: return "أمسية هادئة"
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                NaghamaTheme.backgroundGradient.ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 24) {
                        headerSection
                        quickActionsSection
                        quickLibraryGrid

                        if !library.recentlyPlayed.isEmpty {
                            recentlyPlayedSection
                        }

                        trendingSection
                    }
                    .padding(.top, 10)
                    .padding(.bottom, 24)
                }
                .refreshable {
                    await loadTrending(force: true)
                    await library.scanSharedFolder()
                }
            }
            .navigationBarHidden(true)
        }
        .task {
            if trendingTracks.isEmpty {
                await loadTrending(force: false)
            }
        }
        .sheet(item: $selectedTrackForPlaylist) { track in
            AddToPlaylistSheet(track: track)
                .environmentObject(library)
        }
        .sheet(isPresented: $showAddURL) {
            AddStreamURLSheet()
                .environmentObject(library)
                .environmentObject(player)
        }
        .fileImporter(
            isPresented: $showImporter,
            allowedContentTypes: [.audio],
            allowsMultipleSelection: true
        ) { result in
            if case .success(let urls) = result {
                Task { await library.importFiles(from: urls) }
            }
        }
    }

    private var headerSection: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(greeting)
                    .font(.title.weight(.bold))
                    .foregroundColor(.white)
                Text("استمع لملفاتك أو اكتشف موسيقى حرة ومجانية")
                    .font(.caption)
                    .foregroundColor(NaghamaTheme.textSecondary)
            }
            Spacer()
            ZStack {
                Circle()
                    .fill(NaghamaTheme.accentGradient)
                    .frame(width: 42, height: 42)
                Image(systemName: "waveform")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.black)
            }
        }
        .padding(.horizontal, 16)
    }

    private var quickActionsSection: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                actionChip(title: "استيراد ملفات", icon: "folder.badge.plus", isPrimary: true) {
                    showImporter = true
                }
                actionChip(title: "إضافة رابط", icon: "link.badge.plus", isPrimary: false) {
                    showAddURL = true
                }
                actionChip(title: "بحث سريع", icon: "magnifyingglass", isPrimary: false) {
                    onOpenSearch()
                }
                actionChip(title: "مكتبتي", icon: "square.stack.fill", isPrimary: false) {
                    onOpenLibrary()
                }
            }
            .padding(.horizontal, 16)
        }
    }

    private func actionChip(title: String, icon: String, isPrimary: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.caption.weight(.bold))
                .foregroundColor(isPrimary ? .black : .white)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(
                    Capsule()
                        .fill(isPrimary ? AnyShapeStyle(NaghamaTheme.accent) : AnyShapeStyle(NaghamaTheme.elevated))
                )
                .overlay(
                    Capsule()
                        .stroke(isPrimary ? Color.clear : NaghamaTheme.border, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }

    private var quickLibraryGrid: some View {
        let columns = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]
        return LazyVGrid(columns: columns, spacing: 10) {
            quickCard(
                title: "المفضلة",
                subtitle: "\(library.favoriteTracks.count) مقطع",
                icon: "heart.fill",
                colors: [Color(hex: "14C993"), Color(hex: "0F766E")]
            ) {
                if let first = library.favoriteTracks.first {
                    player.play(first, in: library.favoriteTracks)
                    player.isPlayerPresented = true
                } else {
                    onOpenLibrary()
                }
            }

            quickCard(
                title: "ملفاتي المحلية",
                subtitle: "\(library.localTracks.count) مقطع",
                icon: "internaldrive.fill",
                colors: [Color(hex: "0EA5E9"), Color(hex: "1D4ED8")]
            ) {
                if let first = library.localTracks.first {
                    player.play(first, in: library.localTracks)
                    player.isPlayerPresented = true
                } else {
                    showImporter = true
                }
            }

            ForEach(library.playlists.prefix(2)) { playlist in
                quickCard(
                    title: playlist.name,
                    subtitle: "\(playlist.trackIDs.count) مقطع",
                    icon: "music.note.list",
                    colors: [Color(hex: playlist.accentHex), Color(hex: playlist.accentHex).opacity(0.45)]
                ) {
                    let tracks = library.tracks(for: playlist)
                    if let first = tracks.first {
                        player.play(first, in: tracks)
                        player.isPlayerPresented = true
                    } else {
                        onOpenLibrary()
                    }
                }
            }
        }
        .padding(.horizontal, 16)
    }

    private func quickCard(
        title: String,
        subtitle: String,
        icon: String,
        colors: [Color],
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 48, height: 48)
                    Image(systemName: icon)
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(.white)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.caption.weight(.bold))
                        .foregroundColor(.white)
                        .lineLimit(1)
                    Text(subtitle)
                        .font(.system(size: 10))
                        .foregroundColor(NaghamaTheme.textSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .padding(6)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(NaghamaTheme.surface.opacity(0.95))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(NaghamaTheme.border, lineWidth: 0.7)
            )
        }
        .buttonStyle(.plain)
    }

    private var recentlyPlayedSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("استمعت إليها مؤخراً")
                .font(.headline.weight(.bold))
                .foregroundColor(.white)
                .padding(.horizontal, 16)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 14) {
                    ForEach(library.recentlyPlayed.prefix(10)) { track in
                        Button {
                            player.play(track, in: library.recentlyPlayed)
                        } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                ArtworkView(track: track, size: 132, cornerRadius: 14)
                                Text(track.title)
                                    .font(.caption.weight(.semibold))
                                    .foregroundColor(.white)
                                    .lineLimit(1)
                                    .frame(width: 132, alignment: .leading)
                                Text(track.artist)
                                    .font(.caption2)
                                    .foregroundColor(NaghamaTheme.textSecondary)
                                    .lineLimit(1)
                                    .frame(width: 132, alignment: .leading)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
            }
        }
    }

    private var trendingSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("الأكثر رواجاً الآن")
                        .font(.headline.weight(.bold))
                        .foregroundColor(.white)
                    Text("بث مجاني ومفتوح عبر Audius")
                        .font(.caption2)
                        .foregroundColor(NaghamaTheme.textSecondary)
                }
                Spacer()
                Button {
                    Task { await loadTrending(force: true) }
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.caption.weight(.bold))
                        .foregroundColor(NaghamaTheme.accent)
                        .padding(8)
                        .background(Circle().fill(NaghamaTheme.elevated))
                }
            }
            .padding(.horizontal, 16)

            if isLoadingTrending && trendingTracks.isEmpty {
                VStack(spacing: 10) {
                    ProgressView()
                        .tint(NaghamaTheme.accent)
                    Text("جارٍ تحميل المقاطع الرائجة...")
                        .font(.caption)
                        .foregroundColor(NaghamaTheme.textSecondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 28)
            } else if let trendingError, trendingTracks.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "wifi.exclamationmark")
                        .font(.system(size: 32))
                        .foregroundColor(NaghamaTheme.textMuted)
                    Text(trendingError)
                        .font(.caption)
                        .foregroundColor(NaghamaTheme.textSecondary)
                        .multilineTextAlignment(.center)
                    Button("إعادة المحاولة") {
                        Task { await loadTrending(force: true) }
                    }
                    .font(.caption.weight(.bold))
                    .foregroundColor(.black)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(NaghamaTheme.accent))
                }
                .frame(maxWidth: .infinity)
                .padding(20)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(NaghamaTheme.surface)
                )
                .padding(.horizontal, 16)
            } else {
                LazyVStack(spacing: 4) {
                    ForEach(trendingTracks) { track in
                        TrackRowView(
                            track: track,
                            onTap: {
                                player.play(track, in: trendingTracks)
                            },
                            onAddToPlaylist: {
                                selectedTrackForPlaylist = track
                            },
                            onDelete: nil
                        )
                    }
                }
                .padding(.horizontal, 4)
            }
        }
    }

    private func loadTrending(force: Bool) async {
        if isLoadingTrending { return }
        if !force && !trendingTracks.isEmpty { return }
        isLoadingTrending = true
        trendingError = nil
        do {
            let tracks = try await AudiusService.shared.fetchTrending(limit: 20, apiKey: library.audiusAPIKey)
            trendingTracks = tracks
            if tracks.isEmpty {
                trendingError = "لا توجد مقاطع متاحة حالياً."
            }
        } catch {
            trendingError = error.localizedDescription
        }
        isLoadingTrending = false
    }
}
