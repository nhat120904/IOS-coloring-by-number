import SwiftUI

struct RootView: View {
    @EnvironmentObject private var coordinator: AppCoordinator

    var body: some View {
        NavigationStack(path: $coordinator.path) {
            ZStack {
                AppTheme.background.ignoresSafeArea()

                content
                    .navigationBarHidden(true)
                    .navigationDestination(for: AppRoute.self) { route in
                        switch route {
                        case .categoryDetail(let category):
                            CategoryDetailView(category: category)
                        case .search:
                            SearchView()
                        case .artworkPreview(let artworkID, let lockedPreview):
                            ArtworkPreviewView(artworkID: artworkID, isLockedPreview: lockedPreview)
                        case .editor(let artworkID):
                            ColoringEditorView(artworkID: artworkID)
                        case .completion(let artworkID):
                            CompletionView(artworkID: artworkID)
                        }
                    }
            }
        }
        .sheet(item: sheetBinding) { route in
            switch route {
            case .filter(let category):
                FilterSheetView(category: category)
                    .presentationDetents([.height(460)])
                    .presentationDragIndicator(.hidden)
            case .palette(let artworkID):
                PaletteSheetView(artworkID: artworkID)
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.hidden)
            case .share(let artworkID):
                ShareArtworkSheet(artworkID: artworkID)
                    .presentationDetents([.height(420)])
                    .presentationDragIndicator(.hidden)
            case .paywall:
                EmptyView()
            }
        }
        .fullScreenCover(isPresented: paywallPresented) {
            if case .paywall(let source) = coordinator.modalRoute {
                PremiumPaywallView(source: source)
            }
        }
        .overlay {
            overlayContent
        }
        .overlay(alignment: snackbarAlignment) {
            if let snackbar = coordinator.snackbar {
                SnackbarView(message: snackbar) { action in
                    coordinator.handleSnackbarAction(action)
                }
                .padding(.horizontal, 16)
                .padding(.top, snackbar.style == .offlineBanner ? 18 : 0)
                .padding(.bottom, snackbar.style == .offlineBanner ? 0 : 16)
                .transition(.move(edge: snackbar.style == .offlineBanner ? .top : .bottom).combined(with: .opacity))
                .animation(.spring(duration: 0.3), value: snackbar.id)
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch coordinator.launchPhase {
        case .splash:
            SplashView()
        case .onboarding(let index):
            OnboardingView(index: index)
        case .languageSelection:
            LanguageSelectionView()
        case .notifications:
            NotificationPermissionView()
        case .main:
            MainShellView()
        }
    }

    @ViewBuilder
    private var overlayContent: some View {
        switch coordinator.overlayRoute {
        case .hintDialog(let artworkID):
            DialogOverlay {
                HintDialogView(artworkID: artworkID)
            }
        case .resetDialog(let artworkID):
            DialogOverlay {
                ResetDialogView(artworkID: artworkID)
            }
        case .deleteDialog(let artworkID):
            DialogOverlay {
                DeleteDialogView(artworkID: artworkID)
            }
        case .unlockPremium(let artworkID):
            DialogOverlay {
                UnlockPremiumPopupView(artworkID: artworkID)
            }
        case .none:
            EmptyView()
        }
    }

    private var sheetBinding: Binding<ModalRoute?> {
        Binding(
            get: {
                guard let route = coordinator.modalRoute else { return nil }
                if case .paywall = route {
                    return nil
                }
                return route
            },
            set: { _ in
                coordinator.dismissModal()
            }
        )
    }

    private var paywallPresented: Binding<Bool> {
        Binding(
            get: {
                if case .paywall = coordinator.modalRoute {
                    return true
                }
                return false
            },
            set: { presented in
                if !presented {
                    coordinator.dismissModal()
                }
            }
        )
    }

    private var snackbarAlignment: Alignment {
        coordinator.snackbar?.style == .offlineBanner ? .top : .bottom
    }
}

struct DialogOverlay<Content: View>: View {
    @EnvironmentObject private var coordinator: AppCoordinator
    @ViewBuilder let content: Content

    var body: some View {
        ZStack {
            AppTheme.scrim.ignoresSafeArea()
                .onTapGesture {
                    coordinator.dismissOverlay()
                }

            content
                .padding(.horizontal, 24)
        }
        .transition(.opacity)
    }
}

struct SplashView: View {
    var body: some View {
        VStack(spacing: 20) {
            Spacer()
            ZStack {
                Circle()
                    .fill(AppTheme.tertiary)
                    .frame(width: 96, height: 96)
                Image(systemName: "sparkles")
                    .font(.system(size: 44, weight: .regular))
                    .foregroundStyle(AppTheme.primary)
            }

            Text("app.name".localized)
                .font(AppTextStyle.title())
                .foregroundStyle(AppTheme.neutral)

            Text("splash.subtitle".localized)
                .font(AppTextStyle.bodyMedium())
                .foregroundStyle(AppTheme.muted)

            Spacer()

            Text("v1.0")
                .font(AppTextStyle.label())
                .foregroundStyle(AppTheme.inactive)
                .padding(.bottom, 32)
        }
    }
}

struct OnboardingView: View {
    @EnvironmentObject private var coordinator: AppCoordinator

    let index: Int

    private let pages: [(titleKey: String, bodyKey: String, symbol: String, tint: Color)] = [
        ("onboarding.discover.title", "onboarding.discover.body", "photo.stack", AppTheme.infoForeground),
        ("onboarding.color.title", "onboarding.color.body", "paintpalette", AppTheme.primary),
        ("onboarding.share.title", "onboarding.share.body", "square.and.arrow.up", AppTheme.warningForeground)
    ]

    var body: some View {
        let page = pages[index]

        VStack(alignment: .leading, spacing: 24) {
            HStack {
                Spacer()
                Button("action.skip".localized) {
                    coordinator.skipOnboarding()
                }
                .font(AppTextStyle.bodyMedium())
                .foregroundStyle(AppTheme.primary)
            }
            .padding(.horizontal, AppTheme.pagePadding)

            Spacer()

            ZStack {
                RoundedRectangle(cornerRadius: 32)
                    .fill(page.tint.opacity(0.12))
                    .frame(height: 260)
                Image(systemName: page.symbol)
                    .font(.system(size: 96, weight: .regular))
                    .foregroundStyle(page.tint)
            }
            .padding(.horizontal, AppTheme.pagePadding)

            VStack(alignment: .leading, spacing: 12) {
                Text(page.titleKey.localized)
                    .font(AppTextStyle.title())
                    .foregroundStyle(AppTheme.neutral)
                Text(page.bodyKey.localized)
                    .font(AppTextStyle.bodyMedium())
                    .foregroundStyle(AppTheme.muted)
            }
            .padding(.horizontal, AppTheme.pagePadding)

            HStack(spacing: 8) {
                ForEach(0 ..< pages.count, id: \.self) { dot in
                    Capsule()
                        .fill(dot == index ? AppTheme.primary : AppTheme.outline)
                        .frame(width: dot == index ? 24 : 8, height: 8)
                }
            }
            .padding(.horizontal, AppTheme.pagePadding)

            Spacer()

            HuelyButton(title: index == pages.count - 1 ? "action.continue".localized : "action.next".localized, kind: .primary) {
                coordinator.continueOnboarding()
            }
            .padding(.horizontal, AppTheme.pagePadding)
            .padding(.bottom, 24)
        }
        .padding(.top, 12)
    }
}

struct LanguageSelectionView: View {
    @EnvironmentObject private var coordinator: AppCoordinator
    @State private var selectedLanguageID: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("language.title".localized)
                .font(AppTextStyle.title())
                .foregroundStyle(AppTheme.neutral)
            Text("language.subtitle".localized)
                .font(AppTextStyle.bodyMedium())
                .foregroundStyle(AppTheme.muted)

            ScrollView {
                VStack(spacing: 12) {
                    ForEach(LanguageOption.supported) { option in
                        Button {
                            guard coordinator.canUseLanguage(option) else { return }
                            selectedLanguageID = option.id
                            coordinator.selectLanguage(option)
                        } label: {
                            HStack(spacing: 14) {
                                Text(option.nativeLabel)
                                    .font(AppTextStyle.bodyLarge())
                                    .foregroundStyle(AppTheme.primary)
                                    .frame(width: 42, height: 42)
                                    .background(AppTheme.tertiary)
                                    .clipShape(Circle())

                                VStack(alignment: .leading, spacing: 4) {
                                    Text(option.title)
                                        .font(AppTextStyle.bodyLarge())
                                        .foregroundStyle(AppTheme.neutral)
                                    Text(option.subtitle)
                                        .font(AppTextStyle.bodySmall())
                                        .foregroundStyle(AppTheme.muted)
                                }

                                Spacer()

                                if !coordinator.canUseLanguage(option) {
                                    Text("label.soon".localized)
                                        .font(AppTextStyle.label())
                                        .foregroundStyle(AppTheme.inactive)
                                } else if selectedLanguageID == option.id {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(AppTheme.primary)
                                }
                            }
                            .padding(16)
                            .background(AppTheme.surface)
                            .overlay {
                                RoundedRectangle(cornerRadius: 20)
                                    .stroke(selectedLanguageID == option.id ? AppTheme.primary : AppTheme.outline, lineWidth: 1)
                            }
                            .clipShape(RoundedRectangle(cornerRadius: 20))
                        }
                    }
                }
            }

            HuelyButton(
                title: "action.continue".localized,
                kind: .primary,
                isEnabled: selectedLanguageID != nil
            ) {
                coordinator.continueFromLanguageSelection()
            }
        }
        .padding(AppTheme.pagePadding)
    }
}

struct NotificationPermissionView: View {
    @EnvironmentObject private var coordinator: AppCoordinator

    private let features = [
        "notifications.feature.daily",
        "notifications.feature.streak",
        "notifications.feature.weekly"
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                Spacer()
                Button("action.skip".localized) {
                    coordinator.skipNotifications()
                }
                .font(AppTextStyle.bodyMedium())
                .foregroundStyle(AppTheme.primary)
            }

            Spacer()

            ZStack {
                RoundedRectangle(cornerRadius: 32)
                    .fill(AppTheme.tertiary)
                    .frame(height: 220)
                Image(systemName: "bell.badge")
                    .font(.system(size: 80))
                    .foregroundStyle(AppTheme.primary)
            }

            Text("notifications.title".localized)
                .font(AppTextStyle.title())
                .foregroundStyle(AppTheme.neutral)

            Text("notifications.subtitle".localized)
                .font(AppTextStyle.bodyMedium())
                .foregroundStyle(AppTheme.muted)

            VStack(alignment: .leading, spacing: 12) {
                ForEach(features, id: \.self) { feature in
                    HStack(spacing: 10) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(AppTheme.primary)
                        Text(feature.localized)
                            .font(AppTextStyle.bodyMedium())
                            .foregroundStyle(AppTheme.neutral)
                    }
                }
            }

            Spacer()

            VStack(spacing: 12) {
                HuelyButton(title: "notifications.enable".localized, kind: .primary) {
                    coordinator.enableNotifications()
                }
                HuelyButton(title: "notifications.not_now".localized, kind: .secondary) {
                    coordinator.skipNotifications()
                }
            }
        }
        .padding(AppTheme.pagePadding)
    }
}
