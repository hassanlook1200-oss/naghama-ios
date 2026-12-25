import SwiftUI

struct PlaylistDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var player: AudioPlayerService

    let playlistID: String
    @State private var showDeleteConfirm: Bool = false
    @State private var showAddExistingSheet: Bool = false

    private var playlist: Playlist? {
        library.playlists.first { $0.id == playlistID }
    }

    var body: some View {
        ZStack {
            NaghamaTheme.background.ignoresSafeArea()

            if let playlist {
                let tracks = library.tracks(for: playlist)
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 20) {
                        VStack(spacing: 14) {
                            PlaylistArtworkView(playlist: playlist, size: 168, cornerRadius: 24)
                                .shadow(color: Color(hex: playlist.accentHex).opacity(0.45), radius: 22, y: 12)

                            Text(playlist.name)
                                .font(.title2.weight(.bold))
                                .foregroundColor(.white)

                            Text("\(tracks.count) مقطع")
                                .font(.caption)
                                .foregroundColor(NaghamaTheme.textSecondary)

                            HStack(spacing: 12) {
                                Button {
                                    if let first = tracks.first {
                                        player.isShuffleEnabled = false
                                        player.play(first, in: tracks)
                                        player.isPlayerPresented = true
                                    }
                                } label: {
                                    Label("تشغيل", systemImage: "play.fill")
                                        .font(.subheadline.weight(.bold))
                                        .foregroundColor(.black)
                                        .padding(.horizontal, 26)
                                        .padding(.vertical, 12)
                                        .background(Capsule().fill(NaghamaTheme.accent))
                                }
                                .disabled(tracks.isEmpty)
                                .opacity(tracks.isEmpty ? 0.5 : 1)

                                Button {
                                    if let random = tracks.randomElement() {
                                        player.isShuffleEnabled = true
                                        player.play(random, in: tracks)
                                        player.isPlayerPresented = true
                                    }
                                } label: {
                                    Label("عشوائي", systemImage: "shuffle")
                                        .font(.subheadline.weight(.bold))
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 22)
                                        .padding(.vertical, 12)
                                        .background(Capsule().fill(NaghamaTheme.elevated))
                                }
                                .disabled(tracks.isEmpty)
                                .opacity(tracks.isEmpty ? 0.5 : 1)
                            }
                        }
                        .padding(.top, 16)

                        if tracks.isEmpty {
                            VStack(spacing: 10) {
                                Text("هذه القائمة فارغة حالياً")
                                    .font(.subheadline)
                                    .foregroundColor(NaghamaTheme.textSecondary)
                                Button("إضافة مقاطع من مكتبتك") {
                                    showAddExistingSheet = true
                                }
                                .font(.caption.weight(.bold))
                                .foregroundColor(NaghamaTheme.accent)
                            }
                            .padding(.vertical, 36)
                        } else {
                            LazyVStack(spacing: 4) {
                                ForEach(tracks) { track in
                                    TrackRowView(
                                        track: track,
                                        onTap: {
                                            player.play(track, in: tracks)
                                        },
                                        onAddToPlaylist: nil,
                                        onDelete: {
                                            library.removeTrack(id: track.id, from: playlist)
                                        }
                                    )
                                }
                            }
                            .padding(.horizontal, 4)
                        }
                    }
                    .padding(.bottom, 30)
                }
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        Menu {
                            Button {
                                showAddExistingSheet = true
                            } label: {
                                Label("إضافة مقاطع من المكتبة", systemImage: "plus")
                            }
                            Divider()
                            Button(role: .destructive) {
                                showDeleteConfirm = true
                            } label: {
                                Label("حذف القائمة", systemImage: "trash")
                            }
                        } label: {
                            Image(systemName: "ellipsis.circle")
                                .foregroundColor(.white)
                        }
                    }
                }
                .alert("حذف القائمة؟", isPresented: $showDeleteConfirm) {
                    Button("حذف", role: .destructive) {
                        library.deletePlaylist(playlist)
                        dismiss()
                    }
                    Button("إلغاء", role: .cancel) {}
                } message: {
                    Text("لن يتم حذف الملفات الصوتية نفسها من مكتبتك.")
                }
                .sheet(isPresented: $showAddExistingSheet) {
                    addExistingSheet(playlist: playlist)
                }
            } else {
                Text("القائمة غير موجودة")
                    .foregroundColor(NaghamaTheme.textSecondary)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
    }

    private func addExistingSheet(playlist: Playlist) -> some View {
        NavigationStack {
            ZStack {
                NaghamaTheme.background.ignoresSafeArea()
                if library.savedTracks.isEmpty {
                    Text("مكتبتك فارغة — استورد أغاني أولاً")
                        .foregroundColor(NaghamaTheme.textSecondary)
                } else {
                    List {
                        ForEach(library.savedTracks) { track in
                            let alreadyIn = playlist.trackIDs.contains(track.id)
                            Button {
                                library.addTrack(track, to: playlist)
                            } label: {
                                HStack(spacing: 12) {
                                    ArtworkView(track: track, size: 44, cornerRadius: 8)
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
                                    Spacer()
                                    Image(systemName: alreadyIn ? "checkmark.circle.fill" : "plus.circle")
                                        .foregroundColor(alreadyIn ? NaghamaTheme.accent : NaghamaTheme.textSecondary)
                                }
                            }
                            .listRowBackground(NaghamaTheme.surface)
                        }
                    }
                    .scrollContentBackground(.hidden)
                }
            }
            .navigationTitle("إضافة إلى \(playlist.name)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("تم") { showAddExistingSheet = false }
                }
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
    }
}
