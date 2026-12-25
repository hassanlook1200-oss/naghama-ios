import SwiftUI

enum NaghamaTab: Int, CaseIterable {
    case home
    case search
    case library
    case settings

    var title: String {
        switch self {
        case .home: return "الرئيسية"
        case .search: return "البحث"
        case .library: return "مكتبتي"
        case .settings: return "الإعدادات"
        }
    }

    var icon: String {
        switch self {
        case .home: return "house.fill"
        case .search: return "magnifyingglass"
        case .library: return "square.stack.fill"
        case .settings: return "gearshape.fill"
        }
    }
}

struct MainTabView: View {
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var player: AudioPlayerService

    @State private var selectedTab: NaghamaTab = .home

    var body: some View {
        ZStack(alignment: .bottom) {
            NaghamaTheme.background.ignoresSafeArea()

            Group {
                switch selectedTab {
                case .home:
                    HomeView(onOpenSearch: { selectedTab = .search }, onOpenLibrary: { selectedTab = .library })
                case .search:
                    SearchView()
                case .library:
                    LibraryView()
                case .settings:
                    SettingsView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .safeAreaInset(edge: .bottom) {
                Color.clear.frame(height: player.currentTrack != nil ? 136 : 72)
            }

            VStack(spacing: 8) {
                if let toast = library.toastMessage {
                    Text(toast)
                        .font(.caption.weight(.semibold))
                        .foregroundColor(.black)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 9)
                        .background(Capsule().fill(NaghamaTheme.accent))
                        .shadow(color: .black.opacity(0.35), radius: 10, y: 4)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }

                if let currentTrack = player.currentTrack {
                    MiniPlayerView(track: currentTrack)
                        .padding(.horizontal, 12)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }

                customTabBar
            }
            .padding(.bottom, 6)
        }
        .fullScreenCover(isPresented: $player.isPlayerPresented) {
            NowPlayingView()
                .environmentObject(library)
                .environmentObject(player)
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: player.currentTrack != nil)
    }

    private var customTabBar: some View {
        HStack(spacing: 0) {
            ForEach(NaghamaTab.allCases, id: \.self) { tab in
                let isSelected = selectedTab == tab
                Button {
                    selectedTab = tab
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: tab.icon)
                            .font(.system(size: 19, weight: isSelected ? .bold : .regular))
                        Text(tab.title)
                            .font(.system(size: 10, weight: isSelected ? .bold : .medium))
                    }
                    .foregroundColor(isSelected ? NaghamaTheme.accent : NaghamaTheme.textMuted)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 8)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(NaghamaTheme.surface.opacity(0.88))
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(NaghamaTheme.border, lineWidth: 0.8)
        )
        .padding(.horizontal, 12)
    }
}
