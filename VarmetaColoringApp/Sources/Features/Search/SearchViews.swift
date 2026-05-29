import SwiftUI

struct SearchView: View {
    @EnvironmentObject private var coordinator: AppCoordinator
    @Environment(\.dismiss) private var dismiss
    @FocusState private var isFocused: Bool

    private let trending = ["mandalas", "cats", "zen", "kyoto", "ocean", "anime", "cherry blossom"]

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "chevron.left")
                        .foregroundStyle(AppTheme.neutral)
                }

                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(AppTheme.inactive)
                    TextField("search.placeholder".localized, text: $coordinator.searchQuery)
                        .focused($isFocused)
                        .submitLabel(.search)
                        .onSubmit {
                            coordinator.commitRecentSearch()
                        }
                    if !coordinator.searchQuery.isEmpty {
                        Button {
                            coordinator.setSearchQuery("")
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(AppTheme.inactive)
                        }
                    }
                }
                .padding(.horizontal, 14)
                .frame(height: 48)
                .background(AppTheme.surface)
                .overlay {
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(AppTheme.outline, lineWidth: 1)
                }
                .clipShape(RoundedRectangle(cornerRadius: 16))
            }
            .padding(AppTheme.pagePadding)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    if coordinator.searchQuery.isEmpty {
                        trendingBlock
                        recentBlock
                    } else {
                        Text(String(format: "search.results.count".localized, coordinator.searchResults.count, coordinator.searchQuery))
                            .font(AppTextStyle.bodySmall())
                            .foregroundStyle(AppTheme.muted)

                        if coordinator.isSearching {
                            ProgressView("search.loading".localized)
                                .font(AppTextStyle.bodySmall())
                                .foregroundStyle(AppTheme.muted)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 40)
                        } else if let error = coordinator.searchLoadError {
                            StateCardView(
                                icon: "exclamationmark.icloud",
                                title: error.localizedDescription,
                                message: error == .offline ? "state.offline.message".localized : "state.error.message".localized,
                                tint: AppTheme.infoForeground,
                                actionTitle: "action.retry".localized
                            ) {
                                coordinator.retrySearch()
                            }
                        } else if coordinator.searchResults.isEmpty {
                            StateCardView(
                                icon: "magnifyingglass",
                                title: "search.empty.title".localized,
                                message: "search.empty.message".localized,
                                tint: AppTheme.inactive,
                                actionTitle: nil,
                                action: nil
                            )
                        } else {
                            LazyVGrid(columns: [
                                GridItem(.flexible(), spacing: 14),
                                GridItem(.flexible(), spacing: 14)
                            ], spacing: 18) {
                                ForEach(coordinator.searchResults) { artwork in
                                    ArtworkCardView(artwork: artwork, progress: coordinator.progressByArtworkID[artwork.id]) {
                                        coordinator.commitRecentSearch()
                                        coordinator.openArtwork(artwork)
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, AppTheme.pagePadding)
                .padding(.bottom, 24)
            }
        }
        .background(AppTheme.background)
        .navigationBarBackButtonHidden(true)
        .onAppear {
            isFocused = true
        }
    }

    private var trendingBlock: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("search.trending".localized)
                .font(AppTextStyle.bodyLarge())
                .foregroundStyle(AppTheme.neutral)
            FlexibleChipLayout(items: trending) { query in
                coordinator.setSearchQuery(query)
            }
        }
    }

    private var recentBlock: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("search.recent".localized)
                    .font(AppTextStyle.bodyLarge())
                    .foregroundStyle(AppTheme.neutral)
                Spacer()
                Button("action.clear".localized) {
                    coordinator.clearRecentSearches()
                }
                .font(AppTextStyle.bodySmall())
                .foregroundStyle(AppTheme.primary)
            }

            ForEach(coordinator.settings.recentSearches, id: \.self) { search in
                HStack(spacing: 10) {
                    Image(systemName: "clock.arrow.circlepath")
                        .foregroundStyle(AppTheme.inactive)
                    Button {
                        coordinator.setSearchQuery(search)
                    } label: {
                        Text(search)
                            .font(AppTextStyle.bodyMedium())
                            .foregroundStyle(AppTheme.neutral)
                    }
                    Spacer()
                    Button {
                        coordinator.removeRecentSearch(search)
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(AppTheme.inactive)
                    }
                }
                .padding(.vertical, 8)
            }
        }
    }
}

private struct FlexibleChipLayout: View {
    let items: [String]
    let action: (String) -> Void

    var body: some View {
        let columns = [GridItem(.adaptive(minimum: 90), spacing: 10)]
        LazyVGrid(columns: columns, alignment: .leading, spacing: 10) {
            ForEach(items, id: \.self) { item in
                ChipView(title: item.capitalized, isSelected: false) {
                    action(item)
                }
            }
        }
    }
}
