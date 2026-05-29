import Foundation
import Network
import SwiftUI
import UIKit
import UserNotifications
import WebKit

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

@MainActor
protocol ShareService {
    func makePayload(for artwork: Artwork) -> SharePayload
    func makePreviewImage(for artwork: Artwork, progress: ArtworkProgress?) async -> UIImage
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

    func makePreviewImage(for artwork: Artwork, progress: ArtworkProgress?) async -> UIImage {
        if let imageURL = artwork.imageURL,
           let progress,
           let image = await SVGArtworkExportRenderer.render(artwork: artwork, progress: progress, imageURL: imageURL) {
            return image
        }

        return LocalArtworkExportRenderer.render(artwork: artwork, progress: progress)
    }
}

private enum LocalArtworkExportRenderer {
    static func render(artwork: Artwork, progress: ArtworkProgress?, size: CGSize = CGSize(width: 1200, height: 1200)) -> UIImage {
        guard !artwork.regions.isEmpty else {
            return UIImage.placeholderArtworkImage(accent: UIColor(Color(hex: artwork.accentHex)))
        }

        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { context in
            let bounds = CGRect(origin: .zero, size: size)
            UIColor.white.setFill()
            context.fill(bounds)

            UIColor(Color(hex: artwork.accentHex).opacity(0.22)).setFill()
            UIBezierPath(roundedRect: bounds.insetBy(dx: 42, dy: 42), cornerRadius: 44).fill()

            let artRect = bounds.insetBy(dx: 96, dy: 96)
            UIColor.white.setFill()
            UIBezierPath(roundedRect: artRect, cornerRadius: 28).fill()

            for region in artwork.regions {
                let path = UIBezierPath(cgPath: region.shape.path(in: artRect).cgPath)
                let isFilled = progress?.filledRegionIDs.contains(region.id) ?? false
                let color = artwork.palette.first(where: { $0.id == region.number })
                UIColor(isFilled ? Color(hex: color?.hex ?? artwork.accentHex) : .white).setFill()
                path.fill()

                UIColor(Color.black.opacity(isFilled ? 0.08 : 0.55)).setStroke()
                path.lineWidth = isFilled ? 1.5 : 3
                path.stroke()

                if !isFilled {
                    drawNumber(region.number, at: region.shape.center(in: artRect))
                }
            }
        }
    }

    private static func drawNumber(_ number: Int, at point: CGPoint) {
        let text = "\(number)" as NSString
        let attributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 34, weight: .semibold),
            .foregroundColor: UIColor(red: 0.12, green: 0.13, blue: 0.16, alpha: 1)
        ]
        let textSize = text.size(withAttributes: attributes)
        text.draw(
            at: CGPoint(x: point.x - textSize.width / 2, y: point.y - textSize.height / 2),
            withAttributes: attributes
        )
    }
}

@MainActor
private final class SVGArtworkExportRenderer: NSObject, WKNavigationDelegate {
    private let webView: WKWebView
    private var continuation: CheckedContinuation<Bool, Never>?
    private var timeoutTask: Task<Void, Never>?

    private override init() {
        let configuration = WKWebViewConfiguration()
        webView = WKWebView(frame: CGRect(origin: .zero, size: CGSize(width: 1200, height: 1200)), configuration: configuration)
        webView.isOpaque = false
        webView.backgroundColor = .white
        webView.scrollView.isScrollEnabled = false
        super.init()
        webView.navigationDelegate = self
    }

    static func render(artwork: Artwork, progress: ArtworkProgress, imageURL: URL) async -> UIImage? {
        let renderer = SVGArtworkExportRenderer()
        return await renderer.render(artwork: artwork, progress: progress, imageURL: imageURL)
    }

    private func render(artwork: Artwork, progress: ArtworkProgress, imageURL: URL) async -> UIImage? {
        webView.frame = CGRect(origin: .zero, size: exportSize(for: artwork, progress: progress))
        let didLoad = await load(imageURL)
        guard didLoad else { return nil }

        _ = try? await webView.evaluateJavaScript(exportScript(artwork: artwork, progress: progress))
        let configuration = WKSnapshotConfiguration()
        configuration.rect = webView.bounds
        return try? await webView.takeSnapshot(configuration: configuration)
    }

    private func load(_ url: URL) async -> Bool {
        await withCheckedContinuation { continuation in
            self.continuation = continuation
            timeoutTask?.cancel()
            timeoutTask = Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: 10_000_000_000)
                self?.completeLoad(success: false)
            }
            webView.load(URLRequest(url: url))
        }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        completeLoad(success: true)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        completeLoad(success: false)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        completeLoad(success: false)
    }

    private func completeLoad(success: Bool) {
        timeoutTask?.cancel()
        timeoutTask = nil
        if !success {
            webView.stopLoading()
        }
        continuation?.resume(returning: success)
        continuation = nil
    }

    private func exportSize(for artwork: Artwork, progress: ArtworkProgress) -> CGSize {
        let width = CGFloat(progress.imageWidth ?? artwork.imageWidth ?? 1200)
        let height = CGFloat(progress.imageHeight ?? artwork.imageHeight ?? 1200)
        guard width > 0, height > 0 else { return CGSize(width: 1200, height: 1200) }

        let longestSide: CGFloat = 1600
        if width >= height {
            return CGSize(width: longestSide, height: max(1, longestSide * height / width))
        }
        return CGSize(width: max(1, longestSide * width / height), height: longestSide)
    }

    private func exportScript(artwork: Artwork, progress: ArtworkProgress) -> String {
        let filledIDs = jsonString(Array(progress.filledRegionIDs))
        let palette = jsonString(Dictionary(uniqueKeysWithValues: artwork.palette.map { (String($0.id), $0.hex) }))
        return """
        (function() {
          const filled = new Set(\(filledIDs).map(String));
          const palette = \(palette);
          const svg = document.querySelector("svg");
          if (!svg) { return false; }
          document.documentElement.style.margin = "0";
          document.documentElement.style.width = "100%";
          document.documentElement.style.height = "100%";
          document.documentElement.style.background = "#ffffff";
          document.body.style.margin = "0";
          document.body.style.width = "100%";
          document.body.style.height = "100%";
          document.body.style.overflow = "hidden";
          document.body.style.background = "#ffffff";
          svg.setAttribute("width", "100%");
          svg.setAttribute("height", "100%");
          svg.setAttribute("preserveAspectRatio", "xMidYMid meet");
          svg.style.display = "block";
          svg.style.width = "100%";
          svg.style.height = "100%";
          svg.style.background = "#ffffff";

          const labels = Array.from(svg.querySelectorAll(".label"));
          Array.from(svg.querySelectorAll("path[data-facetId]")).forEach(function(path, index) {
            const facetId = String(path.getAttribute("data-facetId"));
            const colorIndex = path.getAttribute("data-color-index") ||
              path.getAttribute("data-colorIndex") ||
              path.getAttribute("data-colorindex") ||
              path.getAttribute("data-number") ||
              path.getAttribute("data-palette-index");
            const isFilled = filled.has(facetId);
            path.style.fill = isFilled ? (palette[String(colorIndex)] || "#ffffff") : "#ffffff";
            path.style.stroke = isFilled ? "transparent" : (path.getAttribute("stroke") || "#1f2128");
            path.style.strokeWidth = isFilled ? "0" : (path.getAttribute("stroke-width") || "1");
            const label = labels[index];
            if (label) { label.style.display = isFilled ? "none" : ""; }
          });
          return true;
        })();
        """
    }

    private func jsonString<T: Encodable>(_ value: T) -> String {
        guard let data = try? JSONEncoder().encode(value),
              let string = String(data: data, encoding: .utf8) else {
            return "null"
        }
        return string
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
