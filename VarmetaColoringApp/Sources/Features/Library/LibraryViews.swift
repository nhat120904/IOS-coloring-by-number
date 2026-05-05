import SwiftUI

struct MainShellView: View {
    @EnvironmentObject private var coordinator: AppCoordinator

    var body: some View {
        VStack(spacing: 0) {
            Group {
                switch coordinator.selectedTab {
                case .home:
                    HomeView()
                case .categories:
                    CategoriesView()
                case .works:
                    MyWorksView()
                case .profile:
                    ProfileView()
                }
            }
            BottomNavBar(selectedTab: $coordinator.selectedTab)
        }
        .background(AppTheme.background)
        .navigationBarBackButtonHidden(true)
    }
}

struct HomeView: View {
    @EnvironmentObject private var coordinator: AppCoordinator

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 24) {
                topHeader

                SearchFieldCard(text: "search.placeholder".localized) {
                    coordinator.openSearch()
                }

                if let homeLoadError = coordinator.homeLoadError {
                    StateCardView(
                        icon: homeLoadError == .offline ? "wifi.slash" : "exclamationmark.triangle",
                        title: homeLoadError == .offline ? "state.offline.title".localized : "state.error.title".localized,
                        message: homeLoadError == .offline ? "state.offline.message".localized : "state.error.message".localized,
                        tint: homeLoadError == .offline ? AppTheme.infoForeground : AppTheme.warningForeground,
                        actionTitle: "action.retry".localized
                    ) {
                        Task { await coordinator.refreshHome() }
                    }
                }

                if let homeSections = coordinator.homeSections {
                    DailyPickCard(artwork: homeSections.dailyPick) {
                        coordinator.openArtwork(homeSections.dailyPick)
                    }

                    sectionRail(
                        title: "home.new.title".localized,
                        actionTitle: "action.see_all".localized,
                        artworks: homeSections.newThisWeek
                    )

                    sectionRail(
                        title: "home.trending.title".localized,
                        actionTitle: "action.see_all".localized,
                        artworks: homeSections.trending
                    )
                }
            }
            .padding(AppTheme.pagePadding)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
    }

    private var topHeader: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text("home.greeting".localized)
                    .font(AppTextStyle.bodySmall())
                    .foregroundStyle(AppTheme.muted)
                Text("profile.name".localized)
                    .font(AppTextStyle.title())
                    .foregroundStyle(AppTheme.neutral)
            }

            Spacer()

            HStack(spacing: 10) {
                SmallPillButton(label: "\(coordinator.settings.streakCount)", icon: "flame.fill", tint: AppTheme.infoForeground) {}
                SmallPillButton(label: "", icon: "crown.fill", tint: AppTheme.primary) {
                    coordinator.goPremium(source: .homeUpsell)
                }
            }
        }
    }

    private func sectionRail(title: String, actionTitle: String, artworks: [Artwork]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeaderView(title: title, actionTitle: actionTitle) {
                coordinator.selectedTab = .categories
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 14) {
                    ForEach(artworks) { artwork in
                        ArtworkCardView(artwork: artwork, progress: coordinator.progressByArtworkID[artwork.id]) {
                            coordinator.openArtwork(artwork)
                        }
                        .frame(width: 148)
                    }
                }
            }
        }
    }
}

struct CategoriesView: View {
    @EnvironmentObject private var coordinator: AppCoordinator

    private let columns = [
        GridItem(.flexible(), spacing: 14),
        GridItem(.flexible(), spacing: 14)
    ]

    var body: some View {
        VStack(spacing: 0) {
            TopBarView(title: "screen.categories".localized) {
                Color.clear
            } trailing: {
                Button {
                    coordinator.openSearch()
                } label: {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(AppTheme.neutral)
                }
            }

            ScrollView(showsIndicators: false) {
                LazyVGrid(columns: columns, spacing: 16) {
                    ForEach(coordinator.dependencies.artworkRepository.categories()) { category in
                        CategoryCardView(category: category) {
                            coordinator.openCategory(category)
                        }
                    }
                }
                .padding(AppTheme.pagePadding)
                .padding(.bottom, 24)
            }
        }
        .background(AppTheme.background)
        .navigationBarBackButtonHidden(true)
    }
}

private enum QuickFilter: String, CaseIterable, Identifiable {
    case all
    case easy
    case medium
    case hard
    case free

    var id: String { rawValue }
}

struct CategoryDetailView: View {
    @EnvironmentObject private var coordinator: AppCoordinator
    @Environment(\.dismiss) private var dismiss

    let category: ArtworkCategory
    @State private var quickFilter: QuickFilter = .all

    private let columns = [
        GridItem(.flexible(), spacing: 14),
        GridItem(.flexible(), spacing: 14)
    ]

    var body: some View {
        VStack(spacing: 0) {
            TopBarView(title: category.titleKey.localized) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "chevron.left")
                        .foregroundStyle(AppTheme.neutral)
                }
            } trailing: {
                Button {
                    coordinator.openFilters(for: category)
                } label: {
                    Image(systemName: "ellipsis")
                        .rotationEffect(.degrees(90))
                        .foregroundStyle(AppTheme.neutral)
                }
            }

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    Text(String(format: "category.count".localized, filteredArtworks.count))
                        .font(AppTextStyle.bodySmall())
                        .foregroundStyle(AppTheme.muted)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(QuickFilter.allCases) { filter in
                                ChipView(title: chipTitle(for: filter), isSelected: quickFilter == filter) {
                                    quickFilter = filter
                                }
                            }
                        }
                    }

                    LazyVGrid(columns: columns, spacing: 18) {
                        ForEach(filteredArtworks) { artwork in
                            ArtworkCardView(artwork: artwork, progress: coordinator.progressByArtworkID[artwork.id]) {
                                coordinator.openArtwork(artwork)
                            }
                        }
                    }
                }
                .padding(AppTheme.pagePadding)
                .padding(.bottom, 28)
            }
        }
        .background(AppTheme.background)
        .navigationBarBackButtonHidden(true)
    }

    private var filteredArtworks: [Artwork] {
        let artworks = coordinator.artworks(for: category)
        switch quickFilter {
        case .all:
            return artworks
        case .easy:
            return artworks.filter { $0.difficulty == .easy }
        case .medium:
            return artworks.filter { $0.difficulty == .medium }
        case .hard:
            return artworks.filter { $0.difficulty == .hard || $0.difficulty == .expert }
        case .free:
            return artworks.filter { !$0.isPremium }
        }
    }

    private func chipTitle(for filter: QuickFilter) -> String {
        switch filter {
        case .all: "filter.all".localized
        case .easy: "difficulty.easy".localized
        case .medium: "difficulty.medium".localized
        case .hard: "difficulty.hard".localized
        case .free: "filter.free".localized
        }
    }
}

private struct DailyPickCard: View {
    let artwork: Artwork
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("home.daily".localized)
                        .font(AppTextStyle.label())
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(AppTheme.primary)
                        .clipShape(Capsule())

                    Spacer()

                    Text(artwork.titleKey.localized)
                        .font(AppTextStyle.screenTitle())
                        .foregroundStyle(AppTheme.neutral)
                    Text("\(artwork.colorCount) " + "artwork.colors".localized.lowercased() + "  ·  " + artwork.difficulty.titleKey.localized)
                        .font(AppTextStyle.bodySmall())
                        .foregroundStyle(AppTheme.muted)
                }
                .padding(18)

                Spacer()

                ArtworkThumbnailView(artwork: artwork, progress: nil)
                    .frame(width: 134, height: 134)
            }
            .frame(maxWidth: .infinity, minHeight: 150)
            .background(AppTheme.surface)
            .overlay {
                RoundedRectangle(cornerRadius: AppTheme.cardRadius)
                    .stroke(AppTheme.outline, lineWidth: 1)
            }
            .clipShape(RoundedRectangle(cornerRadius: AppTheme.cardRadius))
        }
        .buttonStyle(.plain)
    }
}

private struct CategoryCardView: View {
    let category: ArtworkCategory
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 22)
                        .fill(tint.opacity(0.18))
                        .frame(height: 120)

                    Image(systemName: iconName)
                        .font(.system(size: 40, weight: .regular))
                        .foregroundStyle(tint)
                }

                Text(category.titleKey.localized)
                    .font(AppTextStyle.bodyLarge())
                    .foregroundStyle(AppTheme.neutral)
            }
        }
        .buttonStyle(.plain)
    }

    private var tint: Color {
        switch category {
        case .animals: Color(hex: "#FFD6D6")
        case .flowers: Color(hex: "#FFEFB6")
        case .mandalas: Color(hex: "#E4DBFF")
        case .landscapes: Color(hex: "#D7F3DD")
        case .fantasy: Color(hex: "#DCEBFF")
        }
    }

    private var iconName: String {
        switch category {
        case .animals: "pawprint"
        case .flowers: "leaf"
        case .mandalas: "sparkles"
        case .landscapes: "mountain.2"
        case .fantasy: "moon.stars"
        }
    }
}

private struct SmallPillButton: View {
    let label: String
    let icon: String
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                if !label.isEmpty {
                    Text(label)
                        .font(AppTextStyle.bodySmall())
                        .fontWeight(.semibold)
                }
            }
            .foregroundStyle(tint)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(tint.opacity(0.12))
            .clipShape(Capsule())
        }
    }
}
