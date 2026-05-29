import SwiftUI

struct MyWorksView: View {
    @EnvironmentObject private var coordinator: AppCoordinator

    var body: some View {
        VStack(spacing: 0) {
            TopBarView(title: "screen.works".localized) {
                Color.clear
            } trailing: {
                Button {
                    coordinator.openFilters(for: nil)
                } label: {
                    Image(systemName: "slider.horizontal.3")
                        .foregroundStyle(AppTheme.neutral)
                }
            }

            HStack(spacing: 18) {
                segment("works.segment.progress".localized, index: 0)
                segment("works.segment.completed".localized, index: 1)
            }
            .padding(.horizontal, AppTheme.pagePadding)
            .padding(.top, 8)

            if currentWorks.isEmpty {
                ScrollView {
                    StateCardView(
                        icon: emptyStateIcon,
                        title: emptyStateTitle,
                        message: emptyStateMessage,
                        tint: coordinator.selectedWorksSegment == 0 ? AppTheme.infoForeground : AppTheme.primary,
                        actionTitle: emptyStateActionTitle
                    ) {
                        if coordinator.selectedWorksSegment == 0 {
                            coordinator.selectedTab = .home
                        } else {
                            coordinator.selectedTab = .categories
                        }
                    }
                    .padding(AppTheme.pagePadding)
                }
            } else {
                List {
                    ForEach(currentWorks) { work in
                        WorksRowView(work: work)
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                Button(role: .destructive) {
                                    coordinator.showDeleteDialog(for: work.artwork.id)
                                } label: {
                                    Label("action.delete".localized, systemImage: "trash")
                                }
                                Button {
                                    coordinator.openShareSheet(for: work.artwork.id)
                                } label: {
                                    Label("action.share".localized, systemImage: "square.and.arrow.up")
                                }
                                .tint(AppTheme.primary)
                            }
                            .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                            .listRowBackground(Color.clear)
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }

            HuelyButton(title: "works.find".localized, kind: .secondary) {
                coordinator.selectedTab = .home
            }
            .padding(AppTheme.pagePadding)
        }
        .background(AppTheme.background)
    }

    private var currentWorks: [InProgressWork] {
        coordinator.selectedWorksSegment == 0 ? coordinator.inProgressWorks() : coordinator.completedWorks()
    }

    private var emptyStateIcon: String {
        coordinator.selectedWorksSegment == 0 ? "photo" : "checkmark.seal"
    }

    private var emptyStateTitle: String {
        coordinator.selectedWorksSegment == 0 ? "state.empty.title".localized : "works.completed.empty.title".localized
    }

    private var emptyStateMessage: String {
        coordinator.selectedWorksSegment == 0 ? "state.empty.message".localized : "works.completed.empty.message".localized
    }

    private var emptyStateActionTitle: String {
        coordinator.selectedWorksSegment == 0 ? "action.browse".localized : "action.gallery".localized
    }

    private func segment(_ title: String, index: Int) -> some View {
        Button {
            coordinator.selectedWorksSegment = index
        } label: {
            VStack(spacing: 8) {
                Text(title)
                    .font(AppTextStyle.bodyMedium())
                    .foregroundStyle(coordinator.selectedWorksSegment == index ? AppTheme.primary : AppTheme.inactive)
                Capsule()
                    .fill(coordinator.selectedWorksSegment == index ? AppTheme.primary : .clear)
                    .frame(height: 3)
            }
        }
        .buttonStyle(.plain)
    }
}

private struct WorksRowView: View {
    @EnvironmentObject private var coordinator: AppCoordinator
    let work: InProgressWork

    var body: some View {
        HStack(spacing: 12) {
            ArtworkThumbnailView(artwork: work.artwork, progress: work.progress)
                .frame(width: 84, height: 84)

            VStack(alignment: .leading, spacing: 8) {
                Text(work.artwork.titleKey.localized)
                    .font(AppTextStyle.bodyLarge())
                    .foregroundStyle(AppTheme.neutral)
                Text(subtitle)
                    .font(AppTextStyle.bodySmall())
                    .foregroundStyle(AppTheme.muted)

                ProgressView(value: progressValue)
                    .tint(AppTheme.primary)
            }

            Spacer()

            HuelyButton(
                title: coordinator.selectedWorksSegment == 0 ? "action.resume".localized : "action.share".localized,
                kind: .tonal,
                systemImage: coordinator.selectedWorksSegment == 0 ? "play.fill" : "square.and.arrow.up",
                isFullWidth: false
            ) {
                if coordinator.selectedWorksSegment == 0 {
                    coordinator.startColoring(work.artwork.id)
                } else {
                    coordinator.openShareSheet(for: work.artwork.id)
                }
            }
        }
        .padding(12)
        .background(AppTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: AppTheme.cardRadius))
        .overlay {
            RoundedRectangle(cornerRadius: AppTheme.cardRadius)
                .stroke(AppTheme.outline, lineWidth: 1)
        }
    }

    private var progressValue: Double {
        Double(work.progress.filledRegionIDs.count) / Double(max(work.progress.totalRegionCount(for: work.artwork), 1))
    }

    private var subtitle: String {
        if let completedAt = work.progress.completedAt {
            return completedAt.formatted(date: .abbreviated, time: .omitted)
        }
        if let lastOpened = work.progress.lastOpenedAt {
            return lastOpened.formatted(date: .numeric, time: .omitted)
        }
        return "works.just_now".localized
    }
}
