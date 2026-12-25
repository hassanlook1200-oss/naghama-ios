import SwiftUI
import UniformTypeIdentifiers

enum LibraryFilter: String, CaseIterable {
    case all = "الكل"
    case favorites = "المفضلة"
    case local = "ملفاتي"
    case streams = "الروابط"
    case playlists = "القوائم"
}

struct LibraryView: View {
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var player: AudioPlayerService

    @State private var selectedFilter: LibraryFilter = .all
    @State private var showImporter: Bool = false
    @State private var showAddURL: Bool = false
    @State private var showCreatePlaylist: Bool = false
    @State private var newPlaylistName: String = ""
    @State private var selectedTrackForPlaylist: Track?

    private var displayedTracks: [Track] {
        switch selectedFilter {
        case .all: return library.savedTracks
        case .favorites: return library.favoriteTracks
        case .local: return library.localTracks
        case .streams: return library.streamTracks
        case .playlists: return []
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                NaghamaTheme.background.ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 16) {
                        filterChips
                        importBanner

                        if selectedFilter == .playlists {
                            playlistsSection
                        } else {
                            tracksSection
                        }
                    }
                    .padding(.top, 8)
                    .padding(.bottom, 24)
                }
                .refreshable {
                    await library.scanSharedFolder()
                }
            }
            .navigationTitle("مكتبتي")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button {
                            showImporter = true
                        } label: {
                            Label("استيراد ملفات صوت", systemImage: "folder.badge.plus")
                        }

                        Button {
                            Task { await library.scanSharedFolder() }
                        } label: {
                            Label("فحص مجلد نغمة (ويندوز)", systemImage: "arrow.triangle.2.circlepath")
                        }

                        Button {
                            showAddURL = true
                        } label: {
                            Label("إضافة رابط صوت مباشر", systemImage: "link.badge.plus")
                        }

                        Divider()

                        Button {
                            newPlaylistName = ""
                            showCreatePlaylist = true
                        } label: {
                            Label("إنشاء قائمة تشغيل", systemImage: "music.note.list")
                        }
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title3)
                            .foregroundColor(NaghamaTheme.accent)
                    }
                }
            }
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
        .sheet(isPresented: $showAddURL) {
            AddStreamURLSheet()
                .environmentObject(library)
                .environmentObject(player)
        }
        .sheet(item: $selectedTrackForPlaylist) { track in
            AddToPlaylistSheet(track: track)
                .environmentObject(library)
        }
        .alert("قائمة تشغيل جديدة", isPresented: $showCreatePlaylist) {
            TextField("مثال: أغاني الطريق", text: $newPlaylistName)
            Button("إنشاء") {
                library.createPlaylist(name: newPlaylistName)
                newPlaylistName = ""
            }
            Button("إلغاء", role: .cancel) {}
        }
    }

    private var filterChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(LibraryFilter.allCases, id: \.self) { filter in
                    let active = selectedFilter == filter
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            selectedFilter = filter
                        }
                    } label: {
                        Text(filter.rawValue)
                            .font(.caption.weight(.bold))
                            .foregroundColor(active ? .black : .white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(
                                Capsule()
                                    .fill(active ? NaghamaTheme.accent : NaghamaTheme.elevated)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
        }
    }

    private var importBanner: some View {
        HStack(spacing: 12) {
            Button {
                showImporter = true
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.down.doc.fill")
                        .foregroundColor(NaghamaTheme.accent)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("استيراد أغاني")
                            .font(.caption.weight(.bold))
                            .foregroundColor(.white)
                        Text("MP3 / M4A / WAV")
                            .font(.system(size: 10))
                            .foregroundColor(NaghamaTheme.textSecondary)
                    }
                    Spacer()
                }
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(NaghamaTheme.surface)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(NaghamaTheme.border, lineWidth: 0.7)
                )
            }
            .buttonStyle(.plain)

            Button {
                newPlaylistName = ""
                showCreatePlaylist = true
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "plus.rectangle.on.folder.fill")
                        .foregroundColor(NaghamaTheme.accentSecondary)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("قائمة جديدة")
                            .font(.caption.weight(.bold))
                            .foregroundColor(.white)
                        Text("\(library.playlists.count) قائمة")
                            .font(.system(size: 10))
                            .foregroundColor(NaghamaTheme.textSecondary)
                    }
                    Spacer()
                }
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(NaghamaTheme.surface)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(NaghamaTheme.border, lineWidth: 0.7)
                )
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
    }

    private var playlistsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            if library.playlists.isEmpty {
                emptyState(
                    icon: "music.note.list",
                    title: "لا توجد قوائم تشغيل بعد",
                    subtitle: "أنشئ قائمة لتنظيم أغانيك المفضلة وملفاتك المحلية."
                ) {
                    newPlaylistName = ""
                    showCreatePlaylist = true
                }
            } else {
                ForEach(library.playlists) { playlist in
                    NavigationLink {
                        PlaylistDetailView(playlistID: playlist.id)
                    } label: {
                        HStack(spacing: 12) {
                            PlaylistArtworkView(playlist: playlist, size: 56, cornerRadius: 12)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(playlist.name)
                                    .font(.subheadline.weight(.bold))
                                    .foregroundColor(.white)
                                Text("\(playlist.trackIDs.count) مقطع")
                                    .font(.caption)
                                    .foregroundColor(NaghamaTheme.textSecondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.left")
                                .font(.caption.weight(.bold))
                                .foregroundColor(NaghamaTheme.textMuted)
                        }
                        .padding(10)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(NaghamaTheme.surface)
                        )
                        .padding(.horizontal, 16)
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button(role: .destructive) {
                            library.deletePlaylist(playlist)
                        } label: {
                            Label("حذف القائمة", systemImage: "trash")
                        }
                    }
                }
            }
        }
    }

    private var tracksSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            if displayedTracks.isEmpty {
                emptyState(
                    icon: selectedFilter == .favorites ? "heart" : "music.note",
                    title: selectedFilter == .favorites ? "لا توجد مقاطع مفضلة" : "مكتبتك فارغة حالياً",
                    subtitle: selectedFilter == .favorites
                        ? "اضغط على علامة القلب بجانب أي أغنية لإضافتها هنا."
                        : "استورد ملفاتك من تطبيق الملفات أو انقلها من كمبيوتر ويندوز."
                ) {
                    showImporter = true
                }
            } else {
                HStack {
                    Text("\(displayedTracks.count) مقطع")
                        .font(.caption)
                        .foregroundColor(NaghamaTheme.textSecondary)
                    Spacer()
                    Button {
                        if let first = displayedTracks.first {
                            player.isShuffleEnabled = false
                            player.play(first, in: displayedTracks)
                        }
                    } label: {
                        Label("تشغيل الكل", systemImage: "play.fill")
                            .font(.caption.weight(.bold))
                            .foregroundColor(NaghamaTheme.accent)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 4)

                LazyVStack(spacing: 4) {
                    ForEach(displayedTracks) { track in
                        TrackRowView(
                            track: track,
                            onTap: {
                                player.play(track, in: displayedTracks)
                            },
                            onAddToPlaylist: {
                                selectedTrackForPlaylist = track
                            },
                            onDelete: {
                                library.deleteTrack(track)
                            }
                        )
                    }
                }
                .padding(.horizontal, 4)
            }
        }
    }

    private func emptyState(
        icon: String,
        title: String,
        subtitle: String,
        buttonAction: @escaping () -> Void
    ) -> some View {
        VStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 40))
                .foregroundColor(NaghamaTheme.textMuted)
            Text(title)
                .font(.headline)
                .foregroundColor(.white)
            Text(subtitle)
                .font(.caption)
                .foregroundColor(NaghamaTheme.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
            Button(action: buttonAction) {
                Text(selectedFilter == .playlists ? "إنشاء قائمة" : "استيراد ملفات الآن")
                    .font(.caption.weight(.bold))
                    .foregroundColor(.black)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
                    .background(Capsule().fill(NaghamaTheme.accent))
            }
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 44)
    }
}
