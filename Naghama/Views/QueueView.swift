import SwiftUI

struct QueueView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var player: AudioPlayerService

    var body: some View {
        NavigationStack {
            ZStack {
                NaghamaTheme.background.ignoresSafeArea()

                if player.queue.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "text.line.first.and.arrowtriangle.forward")
                            .font(.system(size: 40))
                            .foregroundColor(NaghamaTheme.textMuted)
                        Text("قائمة الانتظار فارغة")
                            .font(.headline)
                            .foregroundColor(NaghamaTheme.textSecondary)
                    }
                } else {
                    List {
                        ForEach(Array(player.queue.enumerated()), id: \.offset) { index, track in
                            Button {
                                player.jumpToQueueIndex(index)
                            } label: {
                                HStack(spacing: 12) {
                                    ArtworkView(track: track, size: 46, cornerRadius: 8)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(track.title)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundColor(index == player.currentIndex ? NaghamaTheme.accent : .white)
                                            .lineLimit(1)
                                        Text(track.artist)
                                            .font(.caption)
                                            .foregroundColor(NaghamaTheme.textSecondary)
                                            .lineLimit(1)
                                    }
                                    Spacer()
                                    if index == player.currentIndex {
                                        Image(systemName: player.isPlaying ? "waveform" : "pause.fill")
                                            .foregroundColor(NaghamaTheme.accent)
                                    }
                                }
                            }
                            .listRowBackground(
                                index == player.currentIndex
                                ? NaghamaTheme.elevated
                                : NaghamaTheme.surface
                            )
                            .swipeActions(edge: .trailing) {
                                if index != player.currentIndex {
                                    Button(role: .destructive) {
                                        player.removeFromQueue(at: index)
                                    } label: {
                                        Label("إزالة", systemImage: "trash")
                                    }
                                }
                            }
                        }
                    }
                    .listStyle(.insetGrouped)
                    .scrollContentBackground(.hidden)
                }
            }
            .navigationTitle("قائمة الانتظار")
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
