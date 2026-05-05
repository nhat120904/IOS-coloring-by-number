import CoreGraphics
import Foundation

enum LaunchPhase: Equatable {
    case splash
    case onboarding(index: Int)
    case languageSelection
    case notifications
    case main
}

enum TabRoute: String, CaseIterable, Hashable, Identifiable {
    case home
    case categories
    case works
    case profile

    var id: String { rawValue }
}

enum AppRoute: Hashable {
    case categoryDetail(ArtworkCategory)
    case search
    case artworkPreview(String, lockedPreview: Bool)
    case editor(String)
    case completion(String)
}

enum ModalRoute: Identifiable, Equatable {
    case paywall(PremiumSource)
    case filter(ArtworkCategory?)
    case palette(String)
    case share(String)

    var id: String {
        switch self {
        case .paywall(let source):
            "paywall-\(source.rawValue)"
        case .filter(let category):
            "filter-\(category?.rawValue ?? "all")"
        case .palette(let artworkID):
            "palette-\(artworkID)"
        case .share(let artworkID):
            "share-\(artworkID)"
        }
    }
}

enum OverlayRoute: Identifiable, Equatable {
    case hintDialog(String)
    case resetDialog(String)
    case deleteDialog(String)
    case unlockPremium(String)

    var id: String {
        switch self {
        case .hintDialog(let artworkID):
            "hint-\(artworkID)"
        case .resetDialog(let artworkID):
            "reset-\(artworkID)"
        case .deleteDialog(let artworkID):
            "delete-\(artworkID)"
        case .unlockPremium(let artworkID):
            "premium-\(artworkID)"
        }
    }
}

enum ArtworkCategory: String, Codable, CaseIterable, Hashable, Identifiable {
    case animals
    case flowers
    case mandalas
    case landscapes
    case fantasy

    var id: String { rawValue }

    var titleKey: String {
        switch self {
        case .animals: "category.animals"
        case .flowers: "category.flowers"
        case .mandalas: "category.mandalas"
        case .landscapes: "category.landscapes"
        case .fantasy: "category.fantasy"
        }
    }
}

enum ArtworkDifficulty: String, Codable, CaseIterable, Hashable, Identifiable {
    case easy
    case medium
    case hard
    case expert

    var id: String { rawValue }

    var titleKey: String {
        "difficulty.\(rawValue)"
    }
}

enum ColorCountRange: String, Codable, CaseIterable, Hashable, Identifiable {
    case oneToTwenty
    case twentyOneToFifty
    case fiftyOneToOneHundred
    case overOneHundred

    var id: String { rawValue }

    var titleKey: String {
        switch self {
        case .oneToTwenty: "filter.colors.1_20"
        case .twentyOneToFifty: "filter.colors.21_50"
        case .fiftyOneToOneHundred: "filter.colors.51_100"
        case .overOneHundred: "filter.colors.100_plus"
        }
    }

    func contains(_ count: Int) -> Bool {
        switch self {
        case .oneToTwenty: return count <= 20
        case .twentyOneToFifty: return (21 ... 50).contains(count)
        case .fiftyOneToOneHundred: return (51 ... 100).contains(count)
        case .overOneHundred: return count > 100
        }
    }
}

enum ArtworkSort: String, Codable, CaseIterable, Hashable, Identifiable {
    case mostPopular
    case newest
    case mostColorful

    var id: String { rawValue }

    var titleKey: String {
        switch self {
        case .mostPopular: "filter.sort.popular"
        case .newest: "filter.sort.newest"
        case .mostColorful: "filter.sort.colorful"
        }
    }
}

enum AppearanceMode: String, Codable, CaseIterable, Hashable {
    case light
    case dark
    case system
}

enum NotificationPreference: String, Codable, Hashable {
    case notDetermined
    case enabled
    case disabled
}

enum PremiumSource: String, Codable, Hashable {
    case homeUpsell
    case profile
    case artworkGate
    case outOfHints
    case restore
}

enum SnackbarStyle: String, Codable, Equatable {
    case offlineBanner
    case success
    case info
    case warning
    case error
    case action
    case brand
}

enum SnackbarActionKind: String, Codable, Equatable {
    case retryLoad
    case undoDelete
    case openShare
}

enum ShareDestination: String, CaseIterable, Hashable, Identifiable {
    case instagram
    case twitter
    case messages
    case email

    var id: String { rawValue }

    var titleKey: String {
        "share.destination.\(rawValue)"
    }
}

enum AppError: LocalizedError, Equatable {
    case offline
    case artworkNotFound
    case persistenceFailure
    case serverMessage(String)

    var errorDescription: String? {
        switch self {
        case .offline:
            "state.offline.title".localized
        case .artworkNotFound:
            "state.error.title".localized
        case .persistenceFailure:
            "snackbar.error.sync.title".localized
        case .serverMessage(let message):
            message
        }
    }
}

struct PaletteColor: Identifiable, Codable, Hashable {
    let id: Int
    let nameKey: String
    let hex: String
}

struct NormalizedPoint: Codable, Hashable {
    let x: Double
    let y: Double
}

enum RegionShape: Codable, Hashable {
    case rectangle(x: Double, y: Double, width: Double, height: Double, cornerRadius: Double)
    case ellipse(cx: Double, cy: Double, rx: Double, ry: Double)
    case polygon(points: [NormalizedPoint])
}

struct ColorRegion: Identifiable, Codable, Hashable {
    let id: String
    let number: Int
    let shape: RegionShape
}

struct Artwork: Identifiable, Codable, Hashable {
    let id: String
    let titleKey: String
    let subtitleKey: String
    let category: ArtworkCategory
    let difficulty: ArtworkDifficulty
    let estimatedMinutes: Int
    let isPremium: Bool
    let accentHex: String
    let tags: [String]
    let palette: [PaletteColor]
    let regions: [ColorRegion]
    let isNewThisWeek: Bool
    let isTrending: Bool
    let isDailyPick: Bool
    let popularity: Int
    let createdAt: Date
    var thumbnailURL: URL? = nil
    var previewURL: URL? = nil
    var shareURL: URL? = nil
    var imageWidth: Int? = nil
    var imageHeight: Int? = nil

    var colorCount: Int { palette.count }

    func searchTokens() -> [String] {
        let localizedTitle = titleKey.localized.lowercased()
        let localizedSubtitle = subtitleKey.localized.lowercased()
        let localizedCategory = category.titleKey.localized.lowercased()
        return [localizedTitle, localizedSubtitle, localizedCategory] + tags.map { $0.lowercased() }
    }
}

struct ArtworkProgressSnapshot: Codable, Hashable {
    let filledRegionIDs: [String]
    let currentColorNumber: Int?
    let lockedColorNumber: Int?
}

struct ArtworkProgress: Codable, Hashable, Identifiable {
    let id: String
    var sessionID: String? = nil
    var filledRegionIDs: Set<String>
    var currentColorNumber: Int?
    var lockedColorNumber: Int?
    var zoomScale: Double
    var canvasOffsetX: Double
    var canvasOffsetY: Double
    var renderURL: URL? = nil
    var imageWidth: Int? = nil
    var imageHeight: Int? = nil
    var completionPercentage: Int? = nil
    var remainingCounts: [Int: Int]? = nil
    var totalTaps: Int
    var elapsedSeconds: TimeInterval
    var lastOpenedAt: Date?
    var startedAt: Date?
    var completedAt: Date?
    var undoStack: [ArtworkProgressSnapshot]

    var isCompleted: Bool { completedAt != nil }
}

struct FilterState: Codable, Hashable {
    var selectedDifficulties: Set<ArtworkDifficulty>
    var selectedColorRanges: Set<ColorCountRange>
    var sort: ArtworkSort

    static let `default` = FilterState(
        selectedDifficulties: [.easy, .medium, .hard, .expert],
        selectedColorRanges: [.oneToTwenty, .twentyOneToFifty, .fiftyOneToOneHundred, .overOneHundred],
        sort: .mostPopular
    )
}

struct AppSettings: Codable, Hashable {
    var localeCode: String
    var appearance: AppearanceMode
    var notificationPreference: NotificationPreference
    var hasCompletedOnboarding: Bool
    var recentSearches: [String]
    var favoriteArtworkIDs: Set<String>
    var selectedLanguageCode: String
    var hintBalance: Int
    var lastHintRefillDate: Date?
    var streakCount: Int

    static let `default` = AppSettings(
        localeCode: "en",
        appearance: .light,
        notificationPreference: .notDetermined,
        hasCompletedOnboarding: false,
        recentSearches: [],
        favoriteArtworkIDs: [],
        selectedLanguageCode: "en",
        hintBalance: 0,
        lastHintRefillDate: nil,
        streakCount: 12
    )
}

struct PremiumState: Codable, Hashable {
    var isPremiumUnlocked: Bool
    var lastSource: PremiumSource?

    static let locked = PremiumState(isPremiumUnlocked: false, lastSource: nil)
}

struct SnackbarMessage: Identifiable, Equatable {
    let id = UUID()
    let style: SnackbarStyle
    let title: String
    let message: String?
    let actionTitle: String?
    let actionKind: SnackbarActionKind?
}

struct HomeSections: Equatable {
    let dailyPick: Artwork
    let newThisWeek: [Artwork]
    let trending: [Artwork]
}

struct SharePayload: Equatable {
    let artworkID: String
    let title: String
    let subtitle: String
    let shareURL: URL
}

struct DailyRewardResult: Equatable {
    let awardedHints: Int
}

struct LanguageOption: Identifiable, Hashable {
    let id: String
    let title: String
    let subtitle: String
    let nativeLabel: String

    static let supported: [LanguageOption] = [
        LanguageOption(id: "en", title: "English", subtitle: "English (US)", nativeLabel: "EN"),
        LanguageOption(id: "vi", title: "Tiếng Việt", subtitle: "Vietnamese", nativeLabel: "VI"),
        LanguageOption(id: "es", title: "Español", subtitle: "Spanish", nativeLabel: "ES"),
        LanguageOption(id: "fr", title: "Français", subtitle: "French", nativeLabel: "FR"),
        LanguageOption(id: "de", title: "Deutsch", subtitle: "German", nativeLabel: "DE"),
        LanguageOption(id: "ja", title: "日本語", subtitle: "Japanese", nativeLabel: "JA"),
        LanguageOption(id: "ko", title: "한국어", subtitle: "Korean", nativeLabel: "KO"),
        LanguageOption(id: "zh-Hans", title: "中文", subtitle: "Chinese", nativeLabel: "ZH")
    ]
}

struct InProgressWork: Identifiable, Hashable {
    let id: String
    let artwork: Artwork
    let progress: ArtworkProgress
}
