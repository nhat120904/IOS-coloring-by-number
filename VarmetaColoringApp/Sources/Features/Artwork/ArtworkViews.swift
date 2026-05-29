import Photos
import SwiftUI
import UIKit

struct ArtworkPreviewView: View {
    @EnvironmentObject private var coordinator: AppCoordinator
    @Environment(\.dismiss) private var dismiss

    let artworkID: String
    let isLockedPreview: Bool

    var body: some View {
        Group {
            if let artwork = coordinator.artwork(for: artworkID) {
                VStack(spacing: 0) {
                    topBar(artwork: artwork)
                    ScrollView(showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 18) {
                            ArtworkThumbnailView(artwork: artwork, progress: coordinator.progressByArtworkID[artwork.id])
                                .frame(height: 250)
                                .background(Color(hex: artwork.accentHex).opacity(0.30))
                                .clipShape(RoundedRectangle(cornerRadius: 0))

                            VStack(alignment: .leading, spacing: 10) {
                                Text(artwork.titleKey.localized)
                                    .font(AppTextStyle.title())
                                    .foregroundStyle(AppTheme.neutral)
                                Text(artwork.subtitleKey.localized)
                                    .font(AppTextStyle.bodyMedium())
                                    .foregroundStyle(AppTheme.muted)
                            }

                            HStack(spacing: 8) {
                                ArtworkMetricChip(icon: "paintpalette", label: "\(artwork.colorCount) " + "artwork.colors".localized.lowercased())
                                ArtworkMetricChip(icon: "dial.low", label: artwork.difficulty.titleKey.localized)
                                ArtworkMetricChip(icon: "clock", label: "~\(artwork.estimatedMinutes) min")
                            }

                            SectionHeaderView(title: "preview.palette".localized, actionTitle: "action.see_all".localized) {
                                coordinator.openPalette(for: artwork.id)
                            }

                            HStack(spacing: 10) {
                                ForEach(Array(artwork.palette.prefix(7))) { color in
                                    Circle()
                                        .fill(Color(hex: color.hex))
                                        .frame(width: 28, height: 28)
                                }
                                if artwork.palette.count > 7 {
                                    Text("+\(artwork.palette.count - 7)")
                                        .font(AppTextStyle.bodySmall())
                                        .foregroundStyle(AppTheme.muted)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 8)
                                        .background(AppTheme.secondarySurface)
                                        .clipShape(Capsule())
                                }
                            }
                        }
                        .padding(.horizontal, AppTheme.pagePadding)
                        .padding(.bottom, 24)
                    }
                    .safeAreaInset(edge: .bottom) {
                        VStack(spacing: 12) {
                            if artwork.isPremium && !coordinator.premiumState.isPremiumUnlocked {
                                HuelyButton(title: "action.go_premium".localized, kind: .primary) {
                                    coordinator.goPremium(source: .artworkGate)
                                }
                            } else {
                                HuelyButton(title: "action.start_coloring".localized, kind: .primary) {
                                    coordinator.startColoring(artwork.id)
                                }
                            }
                        }
                        .padding(.horizontal, AppTheme.pagePadding)
                        .padding(.top, 12)
                        .padding(.bottom, 8)
                        .background(AppTheme.surface)
                    }
                }
                .background(AppTheme.background)
            } else {
                StateCardView(
                    icon: "xmark.octagon",
                    title: "state.error.title".localized,
                    message: "state.error.message".localized,
                    tint: AppTheme.errorForeground,
                    actionTitle: "action.retry".localized
                ) {}
                .padding(AppTheme.pagePadding)
            }
        }
        .navigationBarBackButtonHidden(true)
    }

    private func topBar(artwork: Artwork) -> some View {
        HStack {
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.left")
                    .foregroundStyle(AppTheme.neutral)
            }

            Spacer()

            Button {
                coordinator.toggleFavorite(artwork.id)
            } label: {
                Image(systemName: coordinator.isFavorite(artwork.id) ? "heart.fill" : "heart")
                    .foregroundStyle(coordinator.isFavorite(artwork.id) ? AppTheme.primary : AppTheme.neutral)
            }

            Button {
                coordinator.openShareSheet(for: artwork.id)
            } label: {
                Image(systemName: "square.and.arrow.up")
                    .foregroundStyle(AppTheme.neutral)
            }
        }
        .padding(.horizontal, AppTheme.pagePadding)
        .frame(height: 56)
    }
}

struct ColoringEditorView: View {
    @EnvironmentObject private var coordinator: AppCoordinator
    @Environment(\.dismiss) private var dismiss

    let artworkID: String

    var body: some View {
        Group {
            if let artwork = coordinator.artwork(for: artworkID) {
                let progress = coordinator.progress(for: artwork)
                VStack(spacing: 0) {
                    let availablePalette = artwork.palette.filter { color in
                        coordinator.remainingCount(for: artwork, number: color.id) > 0
                    }
                    HStack(alignment: .top) {
                        Button {
                            dismiss()
                        } label: {
                            Image(systemName: "xmark")
                                .foregroundStyle(AppTheme.neutral)
                        }

                        VStack(alignment: .leading, spacing: 2) {
                            Text(artwork.titleKey.localized)
                                .font(AppTextStyle.bodyMedium())
                                .foregroundStyle(AppTheme.neutral)
                            Text(editorProgressLabel(artwork: artwork, progress: progress))
                                .font(AppTextStyle.bodySmall())
                                .foregroundStyle(AppTheme.muted)
                        }

                        Spacer()

                        Button {
                            coordinator.undoColoring(for: artwork.id)
                        } label: {
                            Image(systemName: "arrow.uturn.backward")
                                .foregroundStyle(AppTheme.neutral)
                                .frame(width: 36, height: 36)
                        }

                        Button {
                            coordinator.showHintDialog(for: artwork.id)
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "lightbulb")
                                Text("\(coordinator.premiumState.isPremiumUnlocked ? "∞" : coordinator.settings.hintBalance.description)")
                            }
                            .font(AppTextStyle.bodySmall())
                            .foregroundStyle(AppTheme.primary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .background(AppTheme.tertiary)
                            .clipShape(Capsule())
                        }
                    }
                    .padding(.horizontal, AppTheme.pagePadding)
                    .padding(.top, 8)
                    .padding(.bottom, 12)

                    InteractiveArtworkCanvas(artwork: artwork, progress: progress)
                        .padding(.horizontal, AppTheme.pagePadding)
                        .padding(.bottom, 12)
                        .frame(maxWidth: .infinity, minHeight: 360, maxHeight: .infinity)
                        .layoutPriority(1)

                    VStack(spacing: 14) {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(currentColorLabel(for: artwork, progress: progress))
                                    .font(AppTextStyle.bodyMedium())
                                    .foregroundStyle(AppTheme.neutral)
                                if let current = progress.currentColorNumber {
                                    Text(String(format: "editor.remaining".localized, coordinator.remainingCount(for: artwork, number: current)))
                                        .font(AppTextStyle.bodySmall())
                                        .foregroundStyle(AppTheme.muted)
                                }
                            }

                            Spacer()

                            Button {
                                coordinator.openPalette(for: artwork.id)
                            } label: {
                                Image(systemName: "plus.magnifyingglass")
                                    .foregroundStyle(AppTheme.neutral)
                            }

                            Menu {
                                Button("action.palette".localized) {
                                    coordinator.openPalette(for: artwork.id)
                                }
                                Button("action.reset".localized, role: .destructive) {
                                    coordinator.showResetDialog(for: artwork.id)
                                }
                            } label: {
                                Image(systemName: "ellipsis")
                                    .foregroundStyle(AppTheme.neutral)
                            }
                        }

                        if artwork.imageURL != nil {
                            Picker(
                                "editor.fill_mode.title".localized,
                                selection: Binding(
                                    get: { progress.fillMode },
                                    set: { coordinator.updateFillMode($0, artworkID: artwork.id) }
                                )
                            ) {
                                Text("editor.fill_mode.palette".localized).tag(ColoringFillMode.palette)
                                Text("editor.fill_mode.original".localized).tag(ColoringFillMode.sourceImage)
                            }
                            .pickerStyle(.segmented)
                        }

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 12) {
                                ForEach(availablePalette) { color in
                                    VStack(spacing: 6) {
                                        Button {
                                            coordinator.selectColor(color.id, artworkID: artwork.id)
                                        } label: {
                                            ZStack {
                                                Circle()
                                                    .fill(Color(hex: color.hex))
                                                    .frame(width: progress.currentColorNumber == color.id ? 42 : 34, height: progress.currentColorNumber == color.id ? 42 : 34)
                                                if progress.currentColorNumber == color.id {
                                                    Circle()
                                                        .stroke(AppTheme.neutral, lineWidth: 2)
                                                        .frame(width: 46, height: 46)
                                                }
                                                Text("\(color.id)")
                                                    .font(AppTextStyle.bodySmall())
                                                    .fontWeight(.semibold)
                                                    .foregroundStyle(.white)
                                            }
                                        }

                                        Text("\(coordinator.remainingCount(for: artwork, number: color.id))")
                                            .font(AppTextStyle.label())
                                            .foregroundStyle(AppTheme.muted)
                                    }
                                }
                            }
                            .padding(.horizontal, 2)
                            .animation(.spring(response: 0.24, dampingFraction: 0.82), value: availablePalette.map(\.id))
                        }
                    }
                    .padding(.horizontal, AppTheme.pagePadding)
                    .padding(.vertical, 12)
                    .background(AppTheme.surface)
                }
                .background(AppTheme.secondarySurface)
                .navigationBarBackButtonHidden(true)
            }
        }
    }

    private func currentColorLabel(for artwork: Artwork, progress: ArtworkProgress) -> String {
        guard let current = progress.currentColorNumber,
              let color = artwork.palette.first(where: { $0.id == current }) else {
            return "editor.no_color".localized
        }
        return String(format: "editor.current_color".localized, current, color.nameKey.localized)
    }

    private func editorProgressLabel(artwork: Artwork, progress: ArtworkProgress) -> String {
        if let percentage = progress.completionPercentage {
            return "\(percentage)%"
        }
        return String(format: "editor.progress".localized, progress.filledRegionIDs.count, progress.totalRegionCount(for: artwork))
    }
}

struct CompletionView: View {
    @EnvironmentObject private var coordinator: AppCoordinator
    @Environment(\.dismiss) private var dismiss

    let artworkID: String

    var body: some View {
        if let artwork = coordinator.artwork(for: artworkID) {
            let progress = coordinator.progress(for: artwork)
            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    Button {
                        dismiss()
                        coordinator.finishCompletionFlow()
                    } label: {
                        Image(systemName: "xmark")
                            .foregroundStyle(AppTheme.neutral)
                    }
                }
                .padding(.horizontal, AppTheme.pagePadding)
                .padding(.top, 12)

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 20) {
                        ArtworkThumbnailView(artwork: artwork, progress: progress)
                            .frame(height: 210)
                            .padding(.top, 12)

                        HStack(spacing: 6) {
                            ForEach(0 ..< 3, id: \.self) { _ in
                                Image(systemName: "star.fill")
                                    .foregroundStyle(AppTheme.primary)
                            }
                        }

                        Text("completion.title".localized)
                            .font(AppTextStyle.title())
                            .foregroundStyle(AppTheme.neutral)
                        Text(String(format: "completion.body".localized, artwork.titleKey.localized, max(1, Int(progress.elapsedSeconds / 60))))
                            .font(AppTextStyle.bodyMedium())
                            .foregroundStyle(AppTheme.muted)
                            .multilineTextAlignment(.center)

                        HStack(spacing: 12) {
                            statCard(value: "\(artwork.colorCount)", label: "artwork.colors".localized)
                            statCard(value: "\(max(1, Int(progress.elapsedSeconds / 60)))m", label: "completion.time".localized)
                            statCard(value: "\(max(progress.totalTaps, progress.totalRegionCount(for: artwork)))", label: "completion.taps".localized)
                        }

                        HStack(spacing: 12) {
                            HuelyButton(title: "action.save".localized, kind: .secondary) {
                                Task {
                                    let image = await coordinator.dependencies.shareService.makePreviewImage(for: artwork, progress: progress)
                                    UIImageWriteToSavedPhotosAlbum(image, nil, nil, nil)
                                }
                            }
                            HuelyButton(title: "action.share".localized, kind: .primary) {
                                coordinator.openShareSheet(for: artwork.id)
                            }
                        }

                        HuelyButton(title: "action.continue".localized, kind: .tonal) {
                            coordinator.finishCompletionFlow()
                        }
                    }
                    .padding(AppTheme.pagePadding)
                }
            }
            .background(AppTheme.background)
        }
    }

    private func statCard(value: String, label: String) -> some View {
        VStack(spacing: 6) {
            Text(value)
                .font(AppTextStyle.title())
                .foregroundStyle(AppTheme.neutral)
            Text(label)
                .font(AppTextStyle.bodySmall())
                .foregroundStyle(AppTheme.muted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .background(AppTheme.surface)
        .overlay {
            RoundedRectangle(cornerRadius: AppTheme.cardRadius)
                .stroke(AppTheme.outline, lineWidth: 1)
        }
        .clipShape(RoundedRectangle(cornerRadius: AppTheme.cardRadius))
    }
}

struct PremiumPaywallView: View {
    @EnvironmentObject private var coordinator: AppCoordinator
    @Environment(\.dismiss) private var dismiss

    let source: PremiumSource

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button {
                    dismiss()
                    coordinator.dismissModal()
                } label: {
                    Image(systemName: "xmark")
                        .foregroundStyle(AppTheme.neutral)
                }
                Spacer()
                Button("paywall.restore".localized) {
                    coordinator.restorePremium()
                }
                .font(AppTextStyle.bodySmall())
                .foregroundStyle(AppTheme.muted)
            }
            .padding(AppTheme.pagePadding)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    VStack(spacing: 14) {
                        ZStack {
                            Circle()
                                .fill(AppTheme.tertiary)
                                .frame(width: 92, height: 92)
                            Image(systemName: "sparkles")
                                .font(.system(size: 44))
                                .foregroundStyle(AppTheme.primary)
                        }
                        Text("paywall.title".localized)
                            .font(AppTextStyle.title())
                            .foregroundStyle(AppTheme.neutral)
                        Text("paywall.subtitle".localized)
                            .font(AppTextStyle.bodyMedium())
                            .foregroundStyle(AppTheme.muted)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)

                    VStack(alignment: .leading, spacing: 14) {
                        paywallBenefit("paywall.benefit.library".localized)
                        paywallBenefit("paywall.benefit.hints".localized)
                        paywallBenefit("paywall.benefit.ads".localized)
                        paywallBenefit("paywall.benefit.weekly".localized)
                    }

                    VStack(spacing: 12) {
                        planCard(title: "paywall.yearly".localized, badge: "paywall.save".localized, price: "$29.99", subtitle: "paywall.yearly.subtitle".localized, selected: true)
                        planCard(title: "paywall.monthly".localized, badge: nil, price: "$5.99", subtitle: "paywall.monthly.subtitle".localized, selected: false)
                    }
                }
                .padding(AppTheme.pagePadding)
            }

            VStack(spacing: 12) {
                HuelyButton(title: "paywall.cta".localized, kind: .primary) {
                    coordinator.startFreeTrial(source: source)
                }
                Text("paywall.terms".localized)
                    .font(AppTextStyle.bodySmall())
                    .foregroundStyle(AppTheme.muted)
            }
            .padding(AppTheme.pagePadding)
        }
        .background(AppTheme.background.ignoresSafeArea())
    }

    private func paywallBenefit(_ text: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(AppTheme.primary)
            Text(text)
                .font(AppTextStyle.bodyMedium())
                .foregroundStyle(AppTheme.neutral)
        }
    }

    private func planCard(title: String, badge: String?, price: String, subtitle: String, selected: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title)
                    .font(AppTextStyle.bodyLarge())
                    .foregroundStyle(AppTheme.neutral)
                if let badge {
                    Text(badge)
                        .font(AppTextStyle.label())
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(AppTheme.primary)
                        .clipShape(Capsule())
                }
                Spacer()
                Text(price)
                    .font(AppTextStyle.screenTitle())
                    .foregroundStyle(AppTheme.neutral)
            }
            Text(subtitle)
                .font(AppTextStyle.bodySmall())
                .foregroundStyle(AppTheme.muted)
        }
        .padding(16)
        .background(AppTheme.surface)
        .overlay {
            RoundedRectangle(cornerRadius: AppTheme.cardRadius)
                .stroke(selected ? AppTheme.primary : AppTheme.outline, lineWidth: selected ? 2 : 1)
        }
        .clipShape(RoundedRectangle(cornerRadius: AppTheme.cardRadius))
    }
}

struct HintDialogView: View {
    @EnvironmentObject private var coordinator: AppCoordinator
    let artworkID: String

    var body: some View {
        DialogCard(
            icon: "lightbulb",
            title: "dialog.hint.title".localized,
            message: String(format: "dialog.hint.body".localized, coordinator.settings.hintBalance),
            primaryTitle: "action.use_hint".localized,
            primaryAction: { coordinator.confirmHint(for: artworkID) },
            secondaryTitle: "action.cancel".localized,
            secondaryAction: { coordinator.dismissOverlay() }
        )
    }
}

struct ResetDialogView: View {
    @EnvironmentObject private var coordinator: AppCoordinator
    let artworkID: String

    var body: some View {
        DialogCard(
            icon: "arrow.counterclockwise",
            title: "dialog.reset.title".localized,
            message: "dialog.reset.body".localized,
            primaryTitle: "action.reset".localized,
            primaryAction: { coordinator.confirmReset(for: artworkID) },
            secondaryTitle: "action.cancel".localized,
            secondaryAction: { coordinator.dismissOverlay() }
        )
    }
}

struct DeleteDialogView: View {
    @EnvironmentObject private var coordinator: AppCoordinator
    let artworkID: String

    var body: some View {
        let title = coordinator.artwork(for: artworkID)?.titleKey.localized ?? ""
        DialogCard(
            icon: "trash",
            title: "dialog.delete.title".localized,
            message: String(format: "dialog.delete.body".localized, title),
            primaryTitle: "action.delete".localized,
            primaryAction: { coordinator.confirmDelete(for: artworkID) },
            secondaryTitle: "action.cancel".localized,
            secondaryAction: { coordinator.dismissOverlay() }
        )
    }
}

struct UnlockPremiumPopupView: View {
    @EnvironmentObject private var coordinator: AppCoordinator
    let artworkID: String

    var body: some View {
        VStack(spacing: 14) {
            RoundedRectangle(cornerRadius: 22)
                .fill(AppTheme.tertiary)
                .frame(height: 110)
                .overlay {
                    Image(systemName: "crown")
                        .font(.system(size: 42))
                        .foregroundStyle(AppTheme.primary)
                }

            Text("label.premium".localized)
                .font(AppTextStyle.label())
                .foregroundStyle(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(AppTheme.primary)
                .clipShape(Capsule())

            Text("popup.premium.title".localized)
                .font(AppTextStyle.screenTitle())
                .foregroundStyle(AppTheme.neutral)

            Text("popup.premium.body".localized)
                .font(AppTextStyle.bodySmall())
                .foregroundStyle(AppTheme.muted)
                .multilineTextAlignment(.center)

            HuelyButton(title: "paywall.cta".localized, kind: .primary) {
                coordinator.goPremium(source: .artworkGate)
            }
            HuelyButton(title: "popup.preview".localized, kind: .tonal) {
                coordinator.previewLockedArtwork(artworkID)
            }
        }
        .padding(20)
        .background(AppTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 24))
        .frame(maxWidth: 320)
    }
}

struct FilterSheetView: View {
    @EnvironmentObject private var coordinator: AppCoordinator
    let category: ArtworkCategory?

    @State private var workingState: FilterState = .default

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            sheetGrabber

            HStack {
                Text("sheet.filters.title".localized)
                    .font(AppTextStyle.screenTitle())
                    .foregroundStyle(AppTheme.neutral)
                Spacer()
                Button("action.reset".localized) {
                    workingState = .default
                }
                .font(AppTextStyle.bodySmall())
                .foregroundStyle(AppTheme.primary)
            }

            filterSection(title: "sheet.filters.difficulty".localized) {
                flexibleSelection(
                    items: ArtworkDifficulty.allCases.map { ($0.id, $0.titleKey.localized) },
                    selected: workingState.selectedDifficulties.map(\.id)
                ) { selectedID in
                    guard let difficulty = ArtworkDifficulty(rawValue: selectedID) else { return }
                    if workingState.selectedDifficulties.contains(difficulty), workingState.selectedDifficulties.count > 1 {
                        workingState.selectedDifficulties.remove(difficulty)
                    } else {
                        workingState.selectedDifficulties.insert(difficulty)
                    }
                }
            }

            filterSection(title: "sheet.filters.colors".localized) {
                flexibleSelection(
                    items: ColorCountRange.allCases.map { ($0.id, $0.titleKey.localized) },
                    selected: workingState.selectedColorRanges.map(\.id)
                ) { selectedID in
                    guard let range = ColorCountRange(rawValue: selectedID) else { return }
                    if workingState.selectedColorRanges.contains(range), workingState.selectedColorRanges.count > 1 {
                        workingState.selectedColorRanges.remove(range)
                    } else {
                        workingState.selectedColorRanges.insert(range)
                    }
                }
            }

            filterSection(title: "sheet.filters.sort".localized) {
                VStack(spacing: 10) {
                    ForEach(ArtworkSort.allCases) { sort in
                        Button {
                            workingState.sort = sort
                        } label: {
                            HStack {
                                Text(sort.titleKey.localized)
                                    .font(AppTextStyle.bodyMedium())
                                    .foregroundStyle(AppTheme.neutral)
                                Spacer()
                                if workingState.sort == sort {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(AppTheme.primary)
                                }
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 12)
                            .background(workingState.sort == sort ? AppTheme.tertiary : AppTheme.secondarySurface)
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            HuelyButton(title: "action.apply_filters".localized, kind: .primary) {
                coordinator.applyFilters(workingState)
            }
        }
        .padding(AppTheme.pagePadding)
        .onAppear {
            workingState = coordinator.filterState
        }
    }

    private var sheetGrabber: some View {
        Capsule()
            .fill(AppTheme.inactive)
            .frame(width: 42, height: 4)
            .frame(maxWidth: .infinity)
    }

    private func filterSection<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(AppTextStyle.bodyMedium())
                .foregroundStyle(AppTheme.muted)
            content()
        }
    }

    private func flexibleSelection(items: [(String, String)], selected: [String], action: @escaping (String) -> Void) -> some View {
        let columns = [GridItem(.adaptive(minimum: 74), spacing: 10)]
        return LazyVGrid(columns: columns, alignment: .leading, spacing: 10) {
            ForEach(items, id: \.0) { item in
                ChipView(title: item.1, isSelected: selected.contains(item.0)) {
                    action(item.0)
                }
            }
        }
    }
}

struct PaletteSheetView: View {
    @EnvironmentObject private var coordinator: AppCoordinator
    let artworkID: String

    var body: some View {
        if let artwork = coordinator.artwork(for: artworkID) {
            let progress = coordinator.progress(for: artwork)
            let availablePalette = artwork.palette.filter { paletteColor in
                coordinator.remainingCount(for: artwork, number: paletteColor.id) > 0
            }

            VStack(alignment: .leading, spacing: 16) {
                sheetGrabber
                VStack(spacing: 4) {
                    Text("sheet.palette.title".localized)
                        .font(AppTextStyle.screenTitle())
                        .foregroundStyle(AppTheme.neutral)
                    Text(String(format: "sheet.palette.subtitle".localized, artwork.palette.count, progress.filledRegionIDs.count))
                        .font(AppTextStyle.bodySmall())
                        .foregroundStyle(AppTheme.muted)
                }
                .frame(maxWidth: .infinity)

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 16) {
                        if let current = progress.currentColorNumber, let paletteColor = artwork.palette.first(where: { $0.id == current }) {
                            HStack {
                                Text("\(current)")
                                    .font(AppTextStyle.bodyMedium())
                                    .fontWeight(.semibold)
                                    .foregroundStyle(.white)
                                    .frame(width: 34, height: 34)
                                    .background(Color(hex: paletteColor.hex))
                                    .clipShape(RoundedRectangle(cornerRadius: 10))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("sheet.palette.current".localized)
                                        .font(AppTextStyle.bodySmall())
                                        .foregroundStyle(AppTheme.muted)
                                    Text(String(format: "sheet.palette.color_label".localized, paletteColor.nameKey.localized, coordinator.remainingCount(for: artwork, number: current)))
                                        .font(AppTextStyle.bodyMedium())
                                        .foregroundStyle(AppTheme.neutral)
                                }
                                Spacer()
                                Button {
                                    coordinator.toggleColorLock(for: artwork.id)
                                } label: {
                                    Image(systemName: progress.lockedColorNumber == current ? "lock.fill" : "lock.open")
                                        .foregroundStyle(AppTheme.primary)
                                        .frame(width: 40, height: 40)
                                        .background(AppTheme.tertiary)
                                        .clipShape(Circle())
                                }
                            }
                            .padding(12)
                            .background(AppTheme.info.opacity(0.35))
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                        }

                        let columns = [GridItem(.adaptive(minimum: 54), spacing: 12)]
                        LazyVGrid(columns: columns, spacing: 12) {
                            ForEach(availablePalette) { paletteColor in
                                Button {
                                    coordinator.selectColor(paletteColor.id, artworkID: artwork.id)
                                } label: {
                                    Text("\(paletteColor.id)")
                                        .font(AppTextStyle.bodySmall())
                                        .fontWeight(.semibold)
                                        .foregroundStyle(.white)
                                        .frame(width: 46, height: 46)
                                        .background(Color(hex: paletteColor.hex))
                                        .clipShape(RoundedRectangle(cornerRadius: 14))
                                        .overlay {
                                            RoundedRectangle(cornerRadius: 14)
                                                .stroke(progress.currentColorNumber == paletteColor.id ? AppTheme.neutral : .clear, lineWidth: 2)
                                        }
                                }
                            }
                        }
                        .animation(.spring(response: 0.24, dampingFraction: 0.82), value: availablePalette.map(\.id))

                        infoRow(icon: "sparkle.magnifyingglass", text: "sheet.palette.jump".localized)
                        Button {
                            coordinator.toggleColorLock(for: artwork.id)
                        } label: {
                            infoRow(icon: progress.lockedColorNumber == progress.currentColorNumber ? "lock.fill" : "lock.open", text: "sheet.palette.lock".localized)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.bottom, 12)
                }
            }
            .padding(AppTheme.pagePadding)
        }
    }

    private var sheetGrabber: some View {
        Capsule()
            .fill(AppTheme.inactive)
            .frame(width: 42, height: 4)
            .frame(maxWidth: .infinity)
    }

    private func infoRow(icon: String, text: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .foregroundStyle(AppTheme.primary)
            Text(text)
                .font(AppTextStyle.bodySmall())
                .foregroundStyle(AppTheme.neutral)
            Spacer()
        }
        .padding(14)
        .background(AppTheme.info.opacity(0.30))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
}

struct ShareArtworkSheet: View {
    @EnvironmentObject private var coordinator: AppCoordinator

    let artworkID: String
    @State private var shareItems: [Any] = []
    @State private var previewImage: UIImage?
    @State private var showActivityView = false

    var body: some View {
        if let artwork = coordinator.artwork(for: artworkID) {
            let progress = coordinator.progressByArtworkID[artwork.id]
            let payload = coordinator.dependencies.shareService.makePayload(for: artwork)

            VStack(spacing: 16) {
                sheetGrabber

                VStack(spacing: 4) {
                    Text("sheet.share.title".localized)
                        .font(AppTextStyle.screenTitle())
                        .foregroundStyle(AppTheme.neutral)
                    Text(String(format: "sheet.share.subtitle".localized, artwork.titleKey.localized))
                        .font(AppTextStyle.bodySmall())
                        .foregroundStyle(AppTheme.muted)
                }

                ArtworkThumbnailView(artwork: artwork, progress: progress)
                    .frame(height: 110)

                HStack(spacing: 16) {
                    ForEach(ShareDestination.allCases) { destination in
                        Button {
                            Task {
                                let image = await resolvedPreviewImage(for: artwork, progress: progress)
                                shareItems = [image, payload.title, payload.shareURL]
                                showActivityView = true
                            }
                        } label: {
                            VStack(spacing: 10) {
                                Circle()
                                    .fill(AppTheme.tertiary)
                                    .frame(width: 48, height: 48)
                                    .overlay {
                                        Image(systemName: icon(for: destination))
                                            .foregroundStyle(AppTheme.primary)
                                    }
                                Text(destination.titleKey.localized)
                                    .font(AppTextStyle.bodySmall())
                                    .foregroundStyle(AppTheme.neutral)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }

                ShareActionRow(icon: "link", title: "sheet.share.copy".localized) {
                    UIPasteboard.general.string = payload.shareURL.absoluteString
                    coordinator.dismissModal()
                }

                ShareActionRow(icon: "square.and.arrow.down", title: "sheet.share.save".localized) {
                    Task {
                        let image = await resolvedPreviewImage(for: artwork, progress: progress)
                        UIImageWriteToSavedPhotosAlbum(image, nil, nil, nil)
                        coordinator.dismissModal()
                    }
                }
            }
            .padding(AppTheme.pagePadding)
            .task(id: artwork.id + "-\(progress?.filledRegionIDs.count ?? 0)-\(progress?.fillMode.rawValue ?? "none")") {
                previewImage = await coordinator.dependencies.shareService.makePreviewImage(for: artwork, progress: progress)
            }
            .sheet(isPresented: $showActivityView) {
                ActivityView(activityItems: shareItems)
            }
        }
    }

    private func resolvedPreviewImage(for artwork: Artwork, progress: ArtworkProgress?) async -> UIImage {
        if let previewImage {
            return previewImage
        }
        let image = await coordinator.dependencies.shareService.makePreviewImage(for: artwork, progress: progress)
        previewImage = image
        return image
    }

    private var sheetGrabber: some View {
        Capsule()
            .fill(AppTheme.inactive)
            .frame(width: 42, height: 4)
            .frame(maxWidth: .infinity)
    }

    private func icon(for destination: ShareDestination) -> String {
        switch destination {
        case .instagram: "camera"
        case .twitter: "bird"
        case .messages: "message"
        case .email: "envelope"
        }
    }
}

private struct ShareActionRow: View {
    let icon: String
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .foregroundStyle(AppTheme.primary)
                Text(title)
                    .font(AppTextStyle.bodyMedium())
                    .foregroundStyle(AppTheme.neutral)
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(AppTheme.info.opacity(0.30))
            .clipShape(RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
    }
}

private struct DialogCard: View {
    let icon: String
    let title: String
    let message: String
    let primaryTitle: String
    let primaryAction: () -> Void
    let secondaryTitle: String
    let secondaryAction: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Circle()
                .fill(AppTheme.tertiary)
                .frame(width: 54, height: 54)
                .overlay {
                    Image(systemName: icon)
                        .foregroundStyle(AppTheme.primary)
                }

            Text(title)
                .font(AppTextStyle.screenTitle())
                .foregroundStyle(AppTheme.neutral)
            Text(message)
                .font(AppTextStyle.bodySmall())
                .foregroundStyle(AppTheme.muted)
                .multilineTextAlignment(.center)

            HStack(spacing: 12) {
                HuelyButton(title: secondaryTitle, kind: .secondary, action: secondaryAction)
                HuelyButton(title: primaryTitle, kind: .primary, action: primaryAction)
            }
        }
        .padding(20)
        .background(AppTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 24))
        .frame(maxWidth: 320)
    }
}

struct ActivityView: UIViewControllerRepresentable {
    let activityItems: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: activityItems, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
