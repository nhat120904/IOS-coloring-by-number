import SwiftUI

enum HuelyButtonKind {
    case primary
    case secondary
    case tonal
    case ghost
}

struct HuelyButton: View {
    let title: String
    let kind: HuelyButtonKind
    var systemImage: String?
    var isFullWidth = true
    var isEnabled = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let systemImage {
                    Image(systemName: systemImage)
                }
                Text(title)
                    .font(AppTextStyle.bodyMedium())
                    .fontWeight(.semibold)
            }
            .frame(maxWidth: isFullWidth ? .infinity : nil)
            .padding(.vertical, 14)
            .padding(.horizontal, 18)
            .foregroundStyle(foregroundColor)
            .background(backgroundColor)
            .clipShape(Capsule())
            .overlay {
                Capsule().stroke(borderColor, lineWidth: borderColor == .clear ? 0 : 1)
            }
        }
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.5)
    }

    private var backgroundColor: Color {
        switch kind {
        case .primary: AppTheme.primary
        case .secondary: AppTheme.surface
        case .tonal: AppTheme.tertiary
        case .ghost: .clear
        }
    }

    private var foregroundColor: Color {
        switch kind {
        case .primary: .white
        case .secondary, .ghost: AppTheme.neutral
        case .tonal: AppTheme.primary
        }
    }

    private var borderColor: Color {
        switch kind {
        case .primary, .tonal, .ghost:
            .clear
        case .secondary:
            AppTheme.outline
        }
    }
}

struct ChipView: View {
    let title: String
    let isSelected: Bool
    var icon: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let icon {
                    Image(systemName: icon)
                        .font(.system(size: 12, weight: .semibold))
                }
                Text(title)
                    .font(AppTextStyle.bodySmall())
                    .fontWeight(.medium)
            }
            .foregroundStyle(isSelected ? .white : AppTheme.neutral)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(isSelected ? AppTheme.primary : AppTheme.surface)
            .overlay {
                Capsule().stroke(isSelected ? AppTheme.primary : AppTheme.outline, lineWidth: 1)
            }
            .clipShape(Capsule())
        }
    }
}

struct TopBarView<Leading: View, Trailing: View>: View {
    let title: String
    @ViewBuilder var leading: Leading
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(alignment: .center) {
            leading.frame(width: 44, alignment: .leading)
            Spacer()
            Text(title)
                .font(AppTextStyle.screenTitle())
                .foregroundStyle(AppTheme.neutral)
            Spacer()
            trailing.frame(width: 44, alignment: .trailing)
        }
        .padding(.horizontal, AppTheme.pagePadding)
        .frame(height: 56)
    }
}

struct SearchFieldCard: View {
    let text: String
    var showsClear = false
    var onTap: (() -> Void)? = nil
    var onClear: (() -> Void)? = nil

    var body: some View {
        Button {
            onTap?()
        } label: {
            content
        }
        .buttonStyle(.plain)
        .disabled(onTap == nil)
    }

    private var content: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(AppTheme.inactive)
            Text(text)
                .font(AppTextStyle.bodyMedium())
                .foregroundStyle(text.isEmpty ? AppTheme.inactive : AppTheme.neutral)
            Spacer()
            if showsClear {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(AppTheme.inactive)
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
        .contentShape(Rectangle())
    }
}

struct SectionHeaderView: View {
    let title: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        HStack {
            Text(title)
                .font(AppTextStyle.screenTitle())
                .foregroundStyle(AppTheme.neutral)
            Spacer()
            if let actionTitle, let action {
                Button(action: action) {
                    Text(actionTitle)
                        .font(AppTextStyle.bodySmall())
                        .fontWeight(.semibold)
                        .foregroundStyle(AppTheme.primary)
                }
            }
        }
    }
}

struct ArtworkMetricChip: View {
    let icon: String
    let label: String

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .semibold))
            Text(label)
                .font(AppTextStyle.bodySmall())
        }
        .foregroundStyle(AppTheme.primary)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(AppTheme.tertiary)
        .clipShape(Capsule())
    }
}

struct StateCardView: View {
    let icon: String
    let title: String
    let message: String
    let tint: Color
    let actionTitle: String?
    let action: (() -> Void)?

    var body: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(tint.opacity(0.12))
                    .frame(width: 52, height: 52)
                Image(systemName: icon)
                    .foregroundStyle(tint)
            }

            Text(title)
                .font(AppTextStyle.bodyLarge())
                .foregroundStyle(AppTheme.neutral)

            Text(message)
                .font(AppTextStyle.bodySmall())
                .foregroundStyle(AppTheme.muted)
                .multilineTextAlignment(.center)

            if let actionTitle, let action {
                HuelyButton(title: actionTitle, kind: .primary, isFullWidth: false, action: action)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .background(tint.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: AppTheme.cardRadius))
    }
}

struct SnackbarView: View {
    let message: SnackbarMessage
    let action: ((SnackbarActionKind) -> Void)?

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: iconName)
                .foregroundStyle(iconColor)

            VStack(alignment: .leading, spacing: 4) {
                Text(message.title)
                    .font(AppTextStyle.bodyMedium())
                    .foregroundStyle(foreground)
                if let messageText = message.message {
                    Text(messageText)
                        .font(AppTextStyle.bodySmall())
                        .foregroundStyle(foreground.opacity(0.9))
                }
            }

            Spacer()

            if let actionTitle = message.actionTitle, let actionKind = message.actionKind {
                Button(actionTitle) {
                    action?(actionKind)
                }
                .font(AppTextStyle.bodySmall())
                .fontWeight(.semibold)
                .foregroundStyle(actionColor)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(background)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .overlay {
            RoundedRectangle(cornerRadius: 18)
                .stroke(stroke, lineWidth: stroke == .clear ? 0 : 1)
        }
    }

    private var background: Color {
        switch message.style {
        case .offlineBanner, .brand, .action:
            AppTheme.neutral
        case .success:
            AppTheme.success
        case .info:
            AppTheme.info
        case .warning:
            AppTheme.warning
        case .error:
            AppTheme.error
        }
    }

    private var foreground: Color {
        switch message.style {
        case .offlineBanner, .brand, .action:
            .white
        case .success:
            AppTheme.successForeground
        case .info:
            AppTheme.infoForeground
        case .warning:
            AppTheme.warningForeground
        case .error:
            AppTheme.errorForeground
        }
    }

    private var actionColor: Color {
        switch message.style {
        case .offlineBanner, .brand, .action:
            AppTheme.primary
        default:
            foreground
        }
    }

    private var iconColor: Color {
        foreground
    }

    private var stroke: Color {
        switch message.style {
        case .offlineBanner, .brand, .action:
            .clear
        default:
            AppTheme.outline.opacity(0.45)
        }
    }

    private var iconName: String {
        switch message.style {
        case .offlineBanner: "wifi.slash"
        case .success: "checkmark.circle.fill"
        case .info: "gift.fill"
        case .warning: "exclamationmark.triangle.fill"
        case .error: "exclamationmark.octagon.fill"
        case .action: "trash.fill"
        case .brand: "sparkles"
        }
    }
}

struct BottomNavBar: View {
    @Binding var selectedTab: TabRoute

    var body: some View {
        HStack {
            navItem(.home, icon: "house")
            navItem(.categories, icon: "square.grid.2x2")
            navItem(.works, icon: "paintpalette")
            navItem(.profile, icon: "person")
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 12)
        .background(.ultraThinMaterial)
        .overlay(alignment: .top) {
            Divider()
        }
    }

    private func navItem(_ tab: TabRoute, icon: String) -> some View {
        Button {
            selectedTab = tab
        } label: {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .medium))
                Text(title(for: tab))
                    .font(AppTextStyle.label())
            }
            .foregroundStyle(selectedTab == tab ? AppTheme.primary : AppTheme.inactive)
            .frame(maxWidth: .infinity)
        }
    }

    private func title(for tab: TabRoute) -> String {
        switch tab {
        case .home: "tab.home".localized
        case .categories: "tab.categories".localized
        case .works: "tab.works".localized
        case .profile: "tab.profile".localized
        }
    }
}
