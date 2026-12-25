import SwiftUI

struct AddToPlaylistSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var library: LibraryStore

    let track: Track
    @State private var newPlaylistName: String = ""

    var body: some View {
        NavigationStack {
            ZStack {
                NaghamaTheme.background.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 16) {
                        HStack(spacing: 12) {
                            ArtworkView(track: track, size: 48, cornerRadius: 8)
                            VStack(alignment: .leading, spacing: 3) {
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
                        }
                        .padding(12)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(NaghamaTheme.surface)
                        )

                        HStack(spacing: 10) {
                            TextField("اسم قائمة جديدة...", text: $newPlaylistName)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 10)
                                .background(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .fill(NaghamaTheme.elevated)
                                )
                                .foregroundColor(.white)

                            Button {
                                if let playlist = library.createPlaylist(name: newPlaylistName) {
                                    library.addTrack(track, to: playlist)
                                    newPlaylistName = ""
                                    dismiss()
                                }
                            } label: {
                                Text("إنشاء")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundColor(.black)
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 10)
                                    .background(Capsule().fill(NaghamaTheme.accent))
                            }
                            .disabled(newPlaylistName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                            .opacity(newPlaylistName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.5 : 1)
                        }

                        if library.playlists.isEmpty {
                            VStack(spacing: 8) {
                                Image(systemName: "music.note.list")
                                    .font(.system(size: 36))
                                    .foregroundColor(NaghamaTheme.textMuted)
                                Text("لا توجد قوائم تشغيل بعد")
                                    .font(.subheadline)
                                    .foregroundColor(NaghamaTheme.textSecondary)
                            }
                            .padding(.top, 36)
                        } else {
                            VStack(spacing: 8) {
                                ForEach(library.playlists) { playlist in
                                    Button {
                                        library.addTrack(track, to: playlist)
                                        dismiss()
                                    } label: {
                                        HStack(spacing: 12) {
                                            PlaylistArtworkView(playlist: playlist, size: 46, cornerRadius: 10)
                                            VStack(alignment: .leading, spacing: 3) {
                                                Text(playlist.name)
                                                    .font(.subheadline.weight(.semibold))
                                                    .foregroundColor(.white)
                                                Text("\(playlist.trackIDs.count) مقطع")
                                                    .font(.caption)
                                                    .foregroundColor(NaghamaTheme.textSecondary)
                                            }
                                            Spacer()
                                            if playlist.trackIDs.contains(track.id) {
                                                Image(systemName: "checkmark.circle.fill")
                                                    .foregroundColor(NaghamaTheme.accent)
                                            } else {
                                                Image(systemName: "plus.circle")
                                                    .foregroundColor(NaghamaTheme.textSecondary)
                                            }
                                        }
                                        .padding(10)
                                        .background(
                                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                                .fill(NaghamaTheme.surface)
                                        )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    .padding(16)
                }
            }
            .navigationTitle("إضافة إلى قائمة")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("إغلاق") { dismiss() }
                }
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
        .presentationDetents([.medium, .large])
    }
}
