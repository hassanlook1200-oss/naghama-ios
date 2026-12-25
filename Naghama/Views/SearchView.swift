import SwiftUI

struct SearchView: View {
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var player: AudioPlayerService

    @State private var query: String = ""
    @State private var remoteResults: [Track] = []
    @State private var isSearching: Bool = false
    @State private var errorMessage: String?
    @State private var searchTask: Task<Void, Never>?
    @State private var selectedTrackForPlaylist: Track?

    private let browseCategories: [(label: String, query: String, hex: String, icon: String)] = [
        ("موسيقى عربية", "arabic", "0F766E", "music.mic"),
        ("لو-فاي هادئ", "lofi", "6D28D9", "moon.stars.fill"),
        ("إلكتروني", "electronic", "0EA5E9", "waveform.path.ecg"),
        ("راب وهيب هوب", "hip hop", "EA580C", "flame.fill"),
        ("جاز", "jazz", "B45309", "guitars.fill"),
        ("بيانو وتركيز", "piano", "1D4ED8", "pianokeys"),
        ("موسيقى فيلمية", "cinematic", "BE185D", "film.fill"),
        ("طاقة وتمرين", "workout", "DC2626", "bolt.fill")
    ]

    private var localMatches: [Track] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !trimmed.isEmpty else { return [] }
        return library.savedTracks.filter {
            $0.title.lowercased().contains(trimmed) ||
            $0.artist.lowercased().contains(trimmed) ||
            $0.album.lowercased().contains(trimmed)
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                NaghamaTheme.background.ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        searchBar
                            .padding(.horizontal, 16)

                        if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            categoriesGrid
                        } else {
                            resultsSection
                        }
                    }
                    .padding(.top, 10)
                    .padding(.bottom, 24)
                }
            }
            .navigationTitle("البحث")
            .navigationBarTitleDisplayMode(.large)
        }
        .sheet(item: $selectedTrackForPlaylist) { track in
            AddToPlaylistSheet(track: track)
                .environmentObject(library)
        }
    }

    private var searchBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundColor(NaghamaTheme.textSecondary)

            TextField("ابحث عن أغنية أو فنان أو مزاج...", text: $query)
                .foregroundColor(.white)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .onSubmit {
                    performSearch(immediately: true)
                }
                .onChange(of: query) { _ in
                    performSearch(immediately: false)
                }

            if !query.isEmpty {
                Button {
                    query = ""
                    remoteResults = []
                    errorMessage = nil
                    searchTask?.cancel()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(NaghamaTheme.textMuted)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(NaghamaTheme.elevated)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(NaghamaTheme.border, lineWidth: 0.7)
        )
    }

    private var categoriesGrid: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("تصفّح حسب الأجواء")
                .font(.headline.weight(.bold))
                .foregroundColor(.white)
                .padding(.horizontal, 16)

            let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(browseCategories, id: \.query) { cat in
                    Button {
                        query = cat.query
                        performSearch(immediately: true)
                    } label: {
                        ZStack(alignment: .topLeading) {
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [Color(hex: cat.hex), Color(hex: cat.hex).opacity(0.45)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .frame(height: 92)

                            VStack(alignment: .leading, spacing: 8) {
                                Image(systemName: cat.icon)
                                    .font(.system(size: 20, weight: .bold))
                                    .foregroundColor(.white.opacity(0.9))
                                Text(cat.label)
                                    .font(.subheadline.weight(.bold))
                                    .foregroundColor(.white)
                            }
                            .padding(14)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
        }
    }

    private var resultsSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            if !localMatches.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("في مكتبتك")
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(NaghamaTheme.textSecondary)
                        .padding(.horizontal, 16)

                    ForEach(localMatches) { track in
                        TrackRowView(
                            track: track,
                            onTap: {
                                player.play(track, in: localMatches)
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
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("نتائج Audius الحرة")
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(NaghamaTheme.textSecondary)
                    if isSearching {
                        ProgressView()
                            .scaleEffect(0.8)
                            .tint(NaghamaTheme.accent)
                    }
                }
                .padding(.horizontal, 16)

                if let errorMessage, remoteResults.isEmpty && !isSearching {
                    Text(errorMessage)
                        .font(.caption)
                        .foregroundColor(NaghamaTheme.textSecondary)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                } else if !isSearching && remoteResults.isEmpty && localMatches.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 32))
                            .foregroundColor(NaghamaTheme.textMuted)
                        Text("لا توجد نتائج مطابقة")
                            .font(.subheadline)
                            .foregroundColor(NaghamaTheme.textSecondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 36)
                } else {
                    ForEach(remoteResults) { track in
                        TrackRowView(
                            track: track,
                            onTap: {
                                player.play(track, in: remoteResults)
                            },
                            onAddToPlaylist: {
                                selectedTrackForPlaylist = track
                            },
                            onDelete: nil
                        )
                    }
                }
            }
        }
    }

    private func performSearch(immediately: Bool) {
        searchTask?.cancel()
        let currentQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !currentQuery.isEmpty else {
            remoteResults = []
            errorMessage = nil
            isSearching = false
            return
        }

        searchTask = Task {
            if !immediately {
                try? await Task.sleep(nanoseconds: 450_000_000)
            }
            if Task.isCancelled { return }
            isSearching = true
            errorMessage = nil
            do {
                let tracks = try await AudiusService.shared.searchTracks(
                    query: currentQuery,
                    limit: 25,
                    apiKey: library.audiusAPIKey
                )
                if !Task.isCancelled {
                    remoteResults = tracks
                }
            } catch {
                if !Task.isCancelled {
                    errorMessage = error.localizedDescription
                }
            }
            if !Task.isCancelled {
                isSearching = false
            }
        }
    }
}
