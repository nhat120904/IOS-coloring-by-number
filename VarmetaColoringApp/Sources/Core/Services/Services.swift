import Foundation
import Network
import SwiftUI
import UIKit
import UserNotifications

protocol DeviceStateService {
    func loadSettings(deviceID: String) async throws -> (AppSettings, PremiumState)
    func saveSettings(deviceID: String, settings: AppSettings, premiumState: PremiumState) async throws -> AppSettings
    func addFavorite(deviceID: String, artworkID: String) async throws -> AppSettings
    func removeFavorite(deviceID: String, artworkID: String) async throws -> AppSettings
    func claimDailyReward(deviceID: String) async throws -> (awardedHints: Int, settings: AppSettings)
    func unlockPremium(deviceID: String, source: PremiumSource) async throws -> PremiumState
    func restorePremium(deviceID: String) async throws -> PremiumState
}

struct RemoteDeviceStateService: DeviceStateService {
    let apiClient: APIClient

    func loadSettings(deviceID: String) async throws -> (AppSettings, PremiumState) {
        let dto: APIDeviceSettingsDTO = try await apiClient.send("api/devices/\(deviceID)/settings")
        return (dto.appSettings(), dto.premiumState())
    }

    func saveSettings(deviceID: String, settings: AppSettings, premiumState: PremiumState) async throws -> AppSettings {
        let dto: APIDeviceSettingsDTO = try await apiClient.send(
            "api/devices/\(deviceID)/settings",
            method: .patch,
            body: APIDeviceSettingsPatch(settings: settings, premiumState: premiumState)
        )
        return dto.appSettings()
    }

    func addFavorite(deviceID: String, artworkID: String) async throws -> AppSettings {
        let dto: APIDeviceSettingsDTO = try await apiClient.send(
            "api/devices/\(deviceID)/favorites/\(artworkID)",
            method: .put,
            body: Optional<EmptyBody>.none
        )
        return dto.appSettings()
    }

    func removeFavorite(deviceID: String, artworkID: String) async throws -> AppSettings {
        let dto: APIDeviceSettingsDTO = try await apiClient.send(
            "api/devices/\(deviceID)/favorites/\(artworkID)",
            method: .delete,
            body: Optional<EmptyBody>.none
        )
        return dto.appSettings()
    }

    func claimDailyReward(deviceID: String) async throws -> (awardedHints: Int, settings: AppSettings) {
        let dto: APIDailyRewardDTO = try await apiClient.send(
            "api/devices/\(deviceID)/rewards/daily-claim",
            method: .post,
            body: Optional<EmptyBody>.none
        )
        return (dto.awardedHints, dto.settings.appSettings())
    }

    func unlockPremium(deviceID: String, source: PremiumSource) async throws -> PremiumState {
        let dto: APIDeviceSettingsDTO = try await apiClient.send(
            "api/devices/\(deviceID)/premium/unlock",
            method: .post,
            body: APIPremiumRequest(source: source.rawValue)
        )
        return dto.premiumState()
    }

    func restorePremium(deviceID: String) async throws -> PremiumState {
        let dto: APIDeviceSettingsDTO = try await apiClient.send(
            "api/devices/\(deviceID)/premium/restore",
            method: .post,
            body: Optional<EmptyBody>.none
        )
        return dto.premiumState()
    }
}

struct LocalDeviceStateService: DeviceStateService {
    func loadSettings(deviceID: String) async throws -> (AppSettings, PremiumState) {
        throw AppError.offline
    }

    func saveSettings(deviceID: String, settings: AppSettings, premiumState: PremiumState) async throws -> AppSettings {
        settings
    }

    func addFavorite(deviceID: String, artworkID: String) async throws -> AppSettings {
        throw AppError.offline
    }

    func removeFavorite(deviceID: String, artworkID: String) async throws -> AppSettings {
        throw AppError.offline
    }

    func claimDailyReward(deviceID: String) async throws -> (awardedHints: Int, settings: AppSettings) {
        throw AppError.offline
    }

    func unlockPremium(deviceID: String, source: PremiumSource) async throws -> PremiumState {
        PremiumState(isPremiumUnlocked: true, lastSource: source)
    }

    func restorePremium(deviceID: String) async throws -> PremiumState {
        PremiumState(isPremiumUnlocked: true, lastSource: .restore)
    }
}

protocol SubscriptionService {
    func currentState() -> PremiumState
    func unlockPremium(source: PremiumSource)
    func restorePurchases()
}

final class LocalSubscriptionService: SubscriptionService {
    private let defaults: UserDefaults
    private let key = "huely.premium.state"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func currentState() -> PremiumState {
        guard let data = defaults.data(forKey: key),
              let state = try? JSONDecoder().decode(PremiumState.self, from: data) else {
            return .locked
        }
        return state
    }

    func unlockPremium(source: PremiumSource) {
        persist(PremiumState(isPremiumUnlocked: true, lastSource: source))
    }

    func restorePurchases() {
        var state = currentState()
        if !state.isPremiumUnlocked {
            state.isPremiumUnlocked = true
            state.lastSource = .restore
        }
        persist(state)
    }

    private func persist(_ state: PremiumState) {
        defaults.set(try? JSONEncoder.prettyPrinted.encode(state), forKey: key)
    }
}

protocol NotificationService {
    func currentPreference() async -> NotificationPreference
    func requestPermission() async -> NotificationPreference
    func refreshScheduledNotifications(isEnabled: Bool) async
}

struct LocalNotificationService: NotificationService {
    func currentPreference() async -> NotificationPreference {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return .enabled
        case .notDetermined:
            return .notDetermined
        case .denied:
            return .disabled
        @unknown default:
            return .disabled
        }
    }

    func requestPermission() async -> NotificationPreference {
        do {
            let granted = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
            return granted ? .enabled : .disabled
        } catch {
            return .disabled
        }
    }

    func refreshScheduledNotifications(isEnabled: Bool) async {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        guard isEnabled else { return }

        let daily = UNMutableNotificationContent()
        daily.title = "notification.daily.title".localized
        daily.body = "notification.daily.body".localized
        let dailyTrigger = UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: 9, minute: 0), repeats: true)
        try? await center.add(UNNotificationRequest(identifier: "huely.daily", content: daily, trigger: dailyTrigger))

        let streak = UNMutableNotificationContent()
        streak.title = "notification.streak.title".localized
        streak.body = "notification.streak.body".localized
        let streakTrigger = UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: 20, minute: 0), repeats: true)
        try? await center.add(UNNotificationRequest(identifier: "huely.streak", content: streak, trigger: streakTrigger))
    }
}

struct PreviewNotificationService: NotificationService {
    var preferredState: NotificationPreference = .disabled

    func currentPreference() async -> NotificationPreference {
        preferredState
    }

    func requestPermission() async -> NotificationPreference {
        preferredState
    }

    func refreshScheduledNotifications(isEnabled: Bool) async {}
}

protocol ShareService {
    func makePayload(for artwork: Artwork) -> SharePayload
    func makePreviewImage(for artwork: Artwork, progress: ArtworkProgress?) -> UIImage
}

struct LocalShareService: ShareService {
    func makePayload(for artwork: Artwork) -> SharePayload {
        SharePayload(
            artworkID: artwork.id,
            title: artwork.titleKey.localized,
            subtitle: artwork.subtitleKey.localized,
            shareURL: artwork.shareURL ?? URL(string: "https://imagen.var-meta.com/coloringapp/share/images/\(artwork.id)")!
        )
    }

    func makePreviewImage(for artwork: Artwork, progress: ArtworkProgress?) -> UIImage {
        UIImage.placeholderArtworkImage(accent: UIColor(Color(hex: artwork.accentHex)))
    }
}

@MainActor
final class NetworkMonitor: ObservableObject {
    @Published private(set) var isConnected = true

    private let monitor = NWPathMonitor()
    private let queue = DispatchQueue(label: "huely.network.monitor")

    init() {
        monitor.pathUpdateHandler = { [weak self] path in
            Task { @MainActor in
                self?.isConnected = path.status == .satisfied
            }
        }
        monitor.start(queue: queue)
    }

    deinit {
        monitor.cancel()
    }
}
