import SwiftUI

struct ProfileView: View {
    @EnvironmentObject private var coordinator: AppCoordinator

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                TopBarView(title: "screen.profile".localized) {
                    Color.clear
                } trailing: {
                    Image(systemName: "gearshape")
                        .foregroundStyle(AppTheme.neutral)
                }

                VStack(spacing: 10) {
                    ZStack {
                        Circle()
                            .fill(AppTheme.tertiary)
                            .frame(width: 76, height: 76)
                        Image(systemName: "person")
                            .font(.system(size: 28))
                            .foregroundStyle(AppTheme.primary)
                    }
                    Text("profile.name".localized)
                        .font(AppTextStyle.screenTitle())
                        .foregroundStyle(AppTheme.neutral)
                    Text(coordinator.premiumState.isPremiumUnlocked ? "profile.plan.premium".localized : "profile.plan.free".localized)
                        .font(AppTextStyle.bodySmall())
                        .foregroundStyle(AppTheme.primary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(AppTheme.tertiary)
                        .clipShape(Capsule())
                }
                .frame(maxWidth: .infinity)

                statsCard
                premiumCard
                settingsList
            }
            .padding(.horizontal, AppTheme.pagePadding)
            .padding(.bottom, 24)
        }
        .background(AppTheme.background)
    }

    private var statsCard: some View {
        HStack {
            statBlock(title: "profile.stats.completed".localized, value: "\(coordinator.completedWorks().count)")
            Divider().frame(height: 44)
            statBlock(title: "profile.stats.progress".localized, value: "\(coordinator.inProgressWorks().count)")
            Divider().frame(height: 44)
            statBlock(title: "profile.stats.time".localized, value: "\(hoursColored)h")
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .background(AppTheme.info.opacity(0.45))
        .clipShape(RoundedRectangle(cornerRadius: AppTheme.cardRadius))
    }

    private var premiumCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 6) {
                    Text("profile.premium.title".localized)
                        .font(AppTextStyle.bodyLarge())
                        .foregroundStyle(.white)
                    Text("profile.premium.subtitle".localized)
                        .font(AppTextStyle.bodySmall())
                        .foregroundStyle(.white.opacity(0.9))
                }
                Spacer()
                HuelyButton(title: "action.upgrade".localized, kind: .secondary, isFullWidth: false) {
                    coordinator.goPremium(source: .profile)
                }
            }
        }
        .padding(16)
        .background(AppTheme.primary)
        .clipShape(RoundedRectangle(cornerRadius: AppTheme.cardRadius))
    }

    private var settingsList: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("profile.settings".localized)
                .font(AppTextStyle.bodyMedium())
                .foregroundStyle(AppTheme.muted)
                .padding(.bottom, 8)

            settingsRow(icon: "sun.max", title: "profile.appearance".localized, value: appearanceLabel) {
                cycleAppearance()
            }
            settingsRow(icon: "bell", title: "profile.notifications".localized, value: notificationLabel) {
                coordinator.toggleNotificationsSetting()
            }
            settingsRow(icon: "globe", title: "profile.language".localized, value: languageLabel) {
                let next = coordinator.settings.localeCode == "en" ? LanguageOption.supported[1] : LanguageOption.supported[0]
                coordinator.selectLanguage(next)
            }
            settingsRow(icon: "star", title: "profile.rate".localized, value: "") {}

            Button(role: .destructive) {
                coordinator.signOut()
            } label: {
                HStack {
                    Image(systemName: "rectangle.portrait.and.arrow.right")
                    Text("profile.sign_out".localized)
                        .font(AppTextStyle.bodyMedium())
                    Spacer()
                }
                .foregroundStyle(AppTheme.errorForeground)
                .padding(.vertical, 16)
            }
        }
    }

    private func statBlock(title: String, value: String) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(AppTextStyle.screenTitle())
                .foregroundStyle(AppTheme.neutral)
            Text(title)
                .font(AppTextStyle.bodySmall())
                .foregroundStyle(AppTheme.muted)
        }
        .frame(maxWidth: .infinity)
    }

    private func settingsRow(icon: String, title: String, value: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .foregroundStyle(AppTheme.primary)
                Text(title)
                    .font(AppTextStyle.bodyMedium())
                    .foregroundStyle(AppTheme.neutral)
                Spacer()
                if !value.isEmpty {
                    Text(value)
                        .font(AppTextStyle.bodySmall())
                        .foregroundStyle(AppTheme.muted)
                }
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(AppTheme.inactive)
            }
            .padding(.vertical, 16)
        }
        .buttonStyle(.plain)
        .overlay(alignment: .bottom) {
            Divider()
        }
    }

    private var hoursColored: Int {
        Int(coordinator.progressByArtworkID.values.map(\.elapsedSeconds).reduce(0, +) / 3600)
    }

    private var appearanceLabel: String {
        switch coordinator.settings.appearance {
        case .light: "appearance.light".localized
        case .dark: "appearance.dark".localized
        case .system: "appearance.system".localized
        }
    }

    private var notificationLabel: String {
        switch coordinator.settings.notificationPreference {
        case .enabled: "toggle.on".localized
        case .disabled: "toggle.off".localized
        case .notDetermined: "toggle.off".localized
        }
    }

    private var languageLabel: String {
        coordinator.settings.localeCode == "vi" ? "Tiếng Việt" : "English"
    }

    private func cycleAppearance() {
        switch coordinator.settings.appearance {
        case .light:
            coordinator.setAppearance(.dark)
        case .dark:
            coordinator.setAppearance(.system)
        case .system:
            coordinator.setAppearance(.light)
        }
    }
}
