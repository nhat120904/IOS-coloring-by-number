import SwiftUI

enum AppTheme {
    static let primary = Color(hex: "#2794F8")
    static let tertiary = Color(hex: "#EAF6FF")
    static let surface = Color.white
    static let background = Color(hex: "#FBFBFD")
    static let secondarySurface = Color(hex: "#F1F4F8")
    static let outline = Color(hex: "#D7DFEA")
    static let neutral = Color(hex: "#232833")
    static let muted = Color(hex: "#7B8394")
    static let inactive = Color(hex: "#A7AEBC")
    static let success = Color(hex: "#E8F6ED")
    static let successForeground = Color(hex: "#157D3E")
    static let warning = Color(hex: "#FFF4DF")
    static let warningForeground = Color(hex: "#B87400")
    static let error = Color(hex: "#FFF0EE")
    static let errorForeground = Color(hex: "#CC3B2B")
    static let info = Color(hex: "#EEF6FF")
    static let infoForeground = Color(hex: "#2467CE")
    static let scrim = Color.black.opacity(0.42)

    static let pagePadding: CGFloat = 16
    static let sectionGap: CGFloat = 20
    static let cardRadius: CGFloat = 18
    static let pillRadius: CGFloat = 999
}

enum AppTextStyle {
    static func title() -> Font { .system(size: 28, weight: .semibold, design: .rounded) }
    static func screenTitle() -> Font { .system(size: 20, weight: .semibold, design: .rounded) }
    static func bodyLarge() -> Font { .system(size: 16, weight: .medium, design: .rounded) }
    static func bodyMedium() -> Font { .system(size: 14, weight: .medium, design: .rounded) }
    static func bodySmall() -> Font { .system(size: 12, weight: .regular, design: .rounded) }
    static func label() -> Font { .system(size: 11, weight: .medium, design: .rounded) }
}
