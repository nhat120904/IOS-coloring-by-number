import Foundation
import SwiftUI

struct AppDependencies {
    let artworkRepository: ArtworkRepository
    let progressRepository: ProgressRepository
    let settingsRepository: SettingsRepository
    let coloringSessionService: ColoringSessionService
    let deviceStateService: DeviceStateService
    let subscriptionService: SubscriptionService
    let notificationService: NotificationService
    let shareService: ShareService
    let networkMonitor: NetworkMonitor
    let deviceID: String

    @MainActor
    static func live() -> AppDependencies {
        let arguments = ProcessInfo.processInfo.arguments
        let isUITest = arguments.contains("UITEST_MODE")
        let apiClient = APIClient.live(arguments: arguments)
        let defaults = isUITest ? UserDefaults(suiteName: "HuelyUITests") ?? .standard : .standard
        if isUITest {
            defaults.removePersistentDomain(forName: "HuelyUITests")
        }
        let settingsRepository = UserDefaultsSettingsRepository(defaults: defaults)
        let progressBaseDirectory = isUITest ? URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("HuelyUITests", isDirectory: true) : (FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first ?? URL(fileURLWithPath: NSTemporaryDirectory()))
        let artworkRepository: ArtworkRepository = isUITest ? InMemoryArtworkRepository() : RemoteArtworkRepository(apiClient: apiClient)
        let coloringSessionService: ColoringSessionService = isUITest ? LocalColoringSessionService() : RemoteColoringSessionService(apiClient: apiClient)
        let deviceStateService: DeviceStateService = isUITest ? LocalDeviceStateService() : RemoteDeviceStateService(apiClient: apiClient)
        return AppDependencies(
            artworkRepository: artworkRepository,
            progressRepository: FileProgressRepository(baseDirectory: progressBaseDirectory),
            settingsRepository: settingsRepository,
            coloringSessionService: coloringSessionService,
            deviceStateService: deviceStateService,
            subscriptionService: LocalSubscriptionService(defaults: defaults),
            notificationService: isUITest ? PreviewNotificationService() : LocalNotificationService(),
            shareService: LocalShareService(),
            networkMonitor: NetworkMonitor(),
            deviceID: defaults.string(forKey: "huely.device.id") ?? {
                let id = UUID().uuidString
                defaults.set(id, forKey: "huely.device.id")
                return id
            }()
        )
    }
}

@MainActor
final class AppCoordinator: ObservableObject {
    let dependencies: AppDependencies

    @Published var launchPhase: LaunchPhase = .splash
    @Published var selectedTab: TabRoute = .home
    @Published var path: [AppRoute] = []
    @Published var modalRoute: ModalRoute?
    @Published var overlayRoute: OverlayRoute?
    @Published var snackbar: SnackbarMessage?

    @Published var settings: AppSettings
    @Published var premiumState: PremiumState
    @Published var progressByArtworkID: [String: ArtworkProgress] = [:]
    @Published var homeSections: HomeSections?
    @Published var homeLoadError: AppError?
    @Published var artworkLoadError: AppError?
    @Published var filterState: FilterState = .default
    @Published var searchQuery = ""
    @Published var selectedWorksSegment = 0
    @Published var highlightedRegionID: String?
    @Published var lastIncorrectNumber: Int?

    private var snackbarQueue: [SnackbarMessage] = []
    private var snackbarTask: Task<Void, Never>?
    private var deletedWorkCache: InProgressWork?
    private var didBootstrap = false

    init(dependencies: AppDependencies) {
        self.dependencies = dependencies
        self.settings = dependencies.settingsRepository.loadSettings()
        self.premiumState = dependencies.subscriptionService.currentState()
        AppLocalizer.setLanguage(settings.localeCode)

        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("UITEST_SKIP_ONBOARDING") {
            settings.hasCompletedOnboarding = true
            settings.selectedLanguageCode = "en"
            settings.localeCode = "en"
        }
        if arguments.contains("UITEST_UNLOCK_PREMIUM") {
            dependencies.subscriptionService.unlockPremium(source: .restore)
            premiumState = dependencies.subscriptionService.currentState()
        }
    }

    func bootstrapIfNeeded() async {
        guard !didBootstrap else { return }
        didBootstrap = true

        await loadProgress()
        await syncDeviceState()
        await syncNotificationPreference()
        await refreshDailyRewardsIfNeeded()
        await refreshHome()

        try? await Task.sleep(for: .milliseconds(900))

        if settings.hasCompletedOnboarding {
            launchPhase = .main
        } else {
            launchPhase = .onboarding(index: 0)
        }
    }

    func refreshHome() async {
        do {
            homeSections = try await dependencies.artworkRepository.homeSections(isOnline: dependencies.networkMonitor.isConnected)
            homeLoadError = nil
        } catch let error as AppError {
            homeLoadError = error
            homeSections = nil
        } catch {
            homeLoadError = .persistenceFailure
            homeSections = nil
        }

        if !dependencies.networkMonitor.isConnected {
            enqueueSnackbar(
                SnackbarMessage(
                    style: .offlineBanner,
                    title: "snackbar.offline.title".localized,
                    message: "snackbar.offline.message".localized,
                    actionTitle: nil,
                    actionKind: nil
                )
            )
        }
    }

    func continueOnboarding() {
        guard case .onboarding(let index) = launchPhase else { return }
        if index < 2 {
            launchPhase = .onboarding(index: index + 1)
        } else {
            launchPhase = .languageSelection
        }
    }

    func skipOnboarding() {
        launchPhase = .languageSelection
    }

    func selectLanguage(_ option: LanguageOption) {
        settings.selectedLanguageCode = option.id
        settings.localeCode = option.id == "vi" ? "vi" : "en"
        AppLocalizer.setLanguage(settings.localeCode)
        persistSettings()
    }

    func continueFromLanguageSelection() {
        launchPhase = .notifications
    }

    func enableNotifications() {
        Task {
            let preference = await dependencies.notificationService.requestPermission()
            settings.notificationPreference = preference
            persistSettings()
            await dependencies.notificationService.refreshScheduledNotifications(isEnabled: preference == .enabled)
            finishSetup()
        }
    }

    func skipNotifications() {
        settings.notificationPreference = .disabled
        persistSettings()
        finishSetup()
    }

    func finishSetup() {
        settings.hasCompletedOnboarding = true
        persistSettings()
        launchPhase = .main
    }

    func selectTab(_ tab: TabRoute) {
        selectedTab = tab
    }

    func openSearch() {
        if !path.contains(.search) {
            path.append(.search)
        }
    }

    func openCategory(_ category: ArtworkCategory) {
        path.append(.categoryDetail(category))
    }

    func openArtwork(_ artwork: Artwork) {
        artworkLoadError = nil
        if artwork.isPremium && !premiumState.isPremiumUnlocked {
            overlayRoute = .unlockPremium(artwork.id)
        } else {
            path.append(.artworkPreview(artwork.id, lockedPreview: false))
        }
    }

    func previewLockedArtwork(_ artworkID: String) {
        overlayRoute = nil
        path.append(.artworkPreview(artworkID, lockedPreview: true))
    }

    func toggleFavorite(_ artworkID: String) {
        if settings.favoriteArtworkIDs.contains(artworkID) {
            settings.favoriteArtworkIDs.remove(artworkID)
            Task {
                if let remoteSettings = try? await dependencies.deviceStateService.removeFavorite(
                    deviceID: dependencies.deviceID,
                    artworkID: artworkID
                ) {
                    settings = remoteSettings
                    persistSettings(syncRemote: false)
                }
            }
        } else {
            settings.favoriteArtworkIDs.insert(artworkID)
            Task {
                if let remoteSettings = try? await dependencies.deviceStateService.addFavorite(
                    deviceID: dependencies.deviceID,
                    artworkID: artworkID
                ) {
                    settings = remoteSettings
                    persistSettings(syncRemote: false)
                }
            }
        }
        persistSettings()
    }

    func goPremium(source: PremiumSource) {
        modalRoute = .paywall(source)
    }

    func startFreeTrial(source: PremiumSource) {
        dependencies.subscriptionService.unlockPremium(source: source)
        premiumState = dependencies.subscriptionService.currentState()
        Task {
            if let remoteState = try? await dependencies.deviceStateService.unlockPremium(deviceID: dependencies.deviceID, source: source) {
                premiumState = remoteState
                persistSettings()
            }
        }
        modalRoute = nil
        overlayRoute = nil
        enqueueSnackbar(
            SnackbarMessage(
                style: .success,
                title: "snackbar.premium.title".localized,
                message: "snackbar.premium.message".localized,
                actionTitle: nil,
                actionKind: nil
            )
        )
    }

    func restorePremium() {
        dependencies.subscriptionService.restorePurchases()
        premiumState = dependencies.subscriptionService.currentState()
        Task {
            if let remoteState = try? await dependencies.deviceStateService.restorePremium(deviceID: dependencies.deviceID) {
                premiumState = remoteState
                persistSettings()
            }
        }
        enqueueSnackbar(
            SnackbarMessage(
                style: .success,
                title: "snackbar.restore.title".localized,
                message: "snackbar.restore.message".localized,
                actionTitle: nil,
                actionKind: nil
            )
        )
    }

    func showHintDialog(for artworkID: String) {
        if !premiumState.isPremiumUnlocked, settings.hintBalance <= 0 {
            goPremium(source: .outOfHints)
            return
        }
        overlayRoute = .hintDialog(artworkID)
    }

    func confirmHint(for artworkID: String) {
        guard let artwork = try? dependencies.artworkRepository.artwork(id: artworkID) else { return }
        let progress = ensureProgress(for: artwork)
        if let sessionID = progress.sessionID {
            Task {
                if let hint = try? await dependencies.coloringSessionService.hint(
                    sessionID: sessionID,
                    colorIndex: progress.currentColorNumber
                ) {
                    settings.hintBalance = hint.hintBalance
                    persistSettings()
                    highlightedRegionID = "remote-\(hint.x)-\(hint.y)"
                }
                overlayRoute = nil
            }
            return
        }
        highlightedRegionID = ColoringEngine.consumeHint(artwork: artwork, progress: progress, selectedNumber: progress.currentColorNumber)

        if !premiumState.isPremiumUnlocked {
            settings.hintBalance = max(0, settings.hintBalance - 1)
            persistSettings()
            if settings.hintBalance <= 3 {
                enqueueSnackbar(
                    SnackbarMessage(
                        style: .warning,
                        title: "snackbar.hints.low.title".localized,
                        message: String(format: "snackbar.hints.low.message".localized, settings.hintBalance),
                        actionTitle: nil,
                        actionKind: nil
                    )
                )
            }
        }

        overlayRoute = nil
    }

    func showResetDialog(for artworkID: String) {
        overlayRoute = .resetDialog(artworkID)
    }

    func confirmReset(for artworkID: String) {
        guard let artwork = try? dependencies.artworkRepository.artwork(id: artworkID) else { return }
        if progressByArtworkID[artworkID]?.sessionID != nil {
            Task {
                if let progress = try? await dependencies.coloringSessionService.startSession(
                    deviceID: dependencies.deviceID,
                    artworkID: artworkID,
                    reset: true
                ) {
                    updateProgress(progress, for: artworkID)
                }
                highlightedRegionID = nil
                overlayRoute = nil
            }
            return
        }
        let reset = ColoringEngine.reset(artwork: artwork, progress: progress(for: artwork))
        updateProgress(reset, for: artwork.id)
        highlightedRegionID = nil
        overlayRoute = nil
    }

    func showDeleteDialog(for artworkID: String) {
        overlayRoute = .deleteDialog(artworkID)
    }

    func confirmDelete(for artworkID: String) {
        guard let artwork = try? dependencies.artworkRepository.artwork(id: artworkID),
              let progress = progressByArtworkID[artworkID] else { return }
        deletedWorkCache = InProgressWork(id: artworkID, artwork: artwork, progress: progress)
        progressByArtworkID.removeValue(forKey: artworkID)
        persistProgress()
        if let sessionID = progress.sessionID {
            Task { try? await dependencies.coloringSessionService.delete(sessionID: sessionID) }
        }
        overlayRoute = nil
        enqueueSnackbar(
            SnackbarMessage(
                style: .action,
                title: "snackbar.delete.title".localized,
                message: nil,
                actionTitle: "action.undo".localized,
                actionKind: .undoDelete
            )
        )
    }

    func openShareSheet(for artworkID: String) {
        modalRoute = .share(artworkID)
    }

    func openPalette(for artworkID: String) {
        modalRoute = .palette(artworkID)
    }

    func openFilters(for category: ArtworkCategory?) {
        modalRoute = .filter(category)
    }

    func applyFilters(_ filters: FilterState) {
        filterState = filters
        modalRoute = nil
    }

    func clearFilters() {
        filterState = .default
    }

    func setSearchQuery(_ query: String) {
        searchQuery = query
    }

    func commitRecentSearch() {
        let normalized = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalized.isEmpty else { return }
        settings.recentSearches.removeAll { $0.caseInsensitiveCompare(normalized) == .orderedSame }
        settings.recentSearches.insert(normalized, at: 0)
        settings.recentSearches = Array(settings.recentSearches.prefix(5))
        persistSettings()
    }

    func clearRecentSearches() {
        settings.recentSearches = []
        persistSettings()
    }

    func removeRecentSearch(_ value: String) {
        settings.recentSearches.removeAll { $0 == value }
        persistSettings()
    }

    func startColoring(_ artworkID: String) {
        guard let artwork = try? dependencies.artworkRepository.artwork(id: artworkID) else {
            artworkLoadError = .artworkNotFound
            return
        }
        if artwork.isPremium && !premiumState.isPremiumUnlocked {
            goPremium(source: .artworkGate)
            return
        }
        Task {
            do {
                let progress = try await dependencies.coloringSessionService.startSession(
                    deviceID: dependencies.deviceID,
                    artworkID: artworkID,
                    reset: false
                )
                updateProgress(progress, for: artworkID)
            } catch {
                _ = ensureProgress(for: artwork)
            }
            path.append(.editor(artworkID))
        }
    }

    func selectColor(_ number: Int, artworkID: String) {
        guard var progress = progressByArtworkID[artworkID] ?? (try? dependencies.artworkRepository.artwork(id: artworkID)).map({ ColoringEngine.makeDefaultProgress(for: $0) }) else { return }
        progress.currentColorNumber = number
        updateProgress(progress, for: artworkID)
        if let sessionID = progress.sessionID {
            Task {
                _ = try? await dependencies.coloringSessionService.updateState(
                    sessionID: sessionID,
                    currentColorIndex: number,
                    zoomScale: progress.zoomScale,
                    offset: CGSize(width: progress.canvasOffsetX, height: progress.canvasOffsetY)
                )
            }
        }
    }

    func toggleColorLock(for artworkID: String) {
        guard let artwork = try? dependencies.artworkRepository.artwork(id: artworkID) else { return }
        var progress = ensureProgress(for: artwork)
        if progress.lockedColorNumber == progress.currentColorNumber {
            progress.lockedColorNumber = nil
        } else {
            progress.lockedColorNumber = progress.currentColorNumber
        }
        updateProgress(progress, for: artworkID)
    }

    func updateCanvasState(for artworkID: String, zoomScale: Double, offset: CGSize) {
        guard var progress = progressByArtworkID[artworkID] else { return }
        progress.zoomScale = zoomScale
        progress.canvasOffsetX = offset.width
        progress.canvasOffsetY = offset.height
        updateProgress(progress, for: artworkID, persist: false)
        if let sessionID = progress.sessionID {
            Task {
                _ = try? await dependencies.coloringSessionService.updateState(
                    sessionID: sessionID,
                    currentColorIndex: progress.currentColorNumber,
                    zoomScale: zoomScale,
                    offset: offset
                )
            }
        }
    }

    func applyColorTap(x: Int, y: Int, artworkID: String) {
        guard let artwork = try? dependencies.artworkRepository.artwork(id: artworkID) else { return }
        let progress = ensureProgress(for: artwork)
        guard let sessionID = progress.sessionID, let colorNumber = progress.currentColorNumber else {
            applyColorTap(on: nil, artworkID: artworkID)
            return
        }
        Task {
            do {
                let updated = try await dependencies.coloringSessionService.color(
                    sessionID: sessionID,
                    x: x,
                    y: y,
                    colorIndex: colorNumber
                )
                updateProgress(updated, for: artworkID)
                if updated.isCompleted {
                    path.append(.completion(artworkID))
                }
            } catch let appError as AppError {
                enqueueSnackbar(
                    SnackbarMessage(
                        style: .error,
                        title: "snackbar.error.sync.title".localized,
                        message: appError.localizedDescription,
                        actionTitle: nil,
                        actionKind: nil
                    )
                )
            } catch {
                enqueueSnackbar(
                    SnackbarMessage(
                        style: .error,
                        title: "snackbar.error.sync.title".localized,
                        message: "snackbar.error.sync.message".localized,
                        actionTitle: nil,
                        actionKind: nil
                    )
                )
            }
        }
    }

    func applyColorTap(on regionID: String?, artworkID: String) {
        guard let artwork = try? dependencies.artworkRepository.artwork(id: artworkID) else { return }
        let progress = ensureProgress(for: artwork)
        let result = ColoringEngine.applyTap(on: regionID, selectedNumber: progress.currentColorNumber, artwork: artwork, progress: progress)
        updateProgress(result.progress, for: artworkID)
        highlightedRegionID = nil
        lastIncorrectNumber = nil

        switch result.feedback {
        case .filled:
            enqueueSnackbar(
                SnackbarMessage(
                    style: .success,
                    title: "snackbar.saved.title".localized,
                    message: "snackbar.saved.message".localized,
                    actionTitle: nil,
                    actionKind: nil
                )
            )
        case .completed:
            path.append(.completion(artworkID))
            enqueueSnackbar(
                SnackbarMessage(
                    style: .brand,
                    title: "snackbar.complete.title".localized,
                    message: "snackbar.complete.message".localized,
                    actionTitle: "action.share".localized,
                    actionKind: .openShare
                )
            )
        case .wrongColor(let expected):
            lastIncorrectNumber = expected
        case .alreadyFilled, .missingColorSelection:
            break
        }
    }

    func undoColoring(for artworkID: String) {
        guard let artwork = try? dependencies.artworkRepository.artwork(id: artworkID) else { return }
        if let sessionID = progressByArtworkID[artworkID]?.sessionID {
            Task {
                if let updated = try? await dependencies.coloringSessionService.undo(sessionID: sessionID) {
                    updateProgress(updated, for: artworkID)
                }
            }
            return
        }
        let updated = ColoringEngine.undo(artwork: artwork, progress: ensureProgress(for: artwork))
        updateProgress(updated, for: artworkID)
    }

    func finishCompletionFlow() {
        path.removeAll()
        selectedTab = .works
    }

    func setAppearance(_ appearance: AppearanceMode) {
        settings.appearance = appearance
        persistSettings()
    }

    func toggleNotificationsSetting() {
        if settings.notificationPreference == .enabled {
            settings.notificationPreference = .disabled
            persistSettings()
            Task { await dependencies.notificationService.refreshScheduledNotifications(isEnabled: false) }
        } else {
            enableNotifications()
        }
    }

    func signOut() {
        let language = settings.selectedLanguageCode
        settings = .default
        settings.selectedLanguageCode = language
        settings.localeCode = language == "vi" ? "vi" : "en"
        AppLocalizer.setLanguage(settings.localeCode)
        premiumState = .locked
        progressByArtworkID = [:]
        persistSettings()
        persistProgress()
        launchPhase = .splash
        didBootstrap = false
        Task { await bootstrapIfNeeded() }
    }

    func handleSnackbarAction(_ kind: SnackbarActionKind) {
        switch kind {
        case .retryLoad:
            Task { await refreshHome() }
        case .undoDelete:
            guard let deletedWorkCache else { return }
            progressByArtworkID[deletedWorkCache.artwork.id] = deletedWorkCache.progress
            persistProgress()
            self.deletedWorkCache = nil
        case .openShare:
            if case .completion(let artworkID) = path.last {
                openShareSheet(for: artworkID)
            }
        }
        snackbar = nil
    }

    func dismissModal() {
        modalRoute = nil
    }

    func dismissOverlay() {
        overlayRoute = nil
    }

    func artwork(for id: String) -> Artwork? {
        try? dependencies.artworkRepository.artwork(id: id)
    }

    func progress(for artwork: Artwork) -> ArtworkProgress {
        progressByArtworkID[artwork.id] ?? ColoringEngine.makeDefaultProgress(for: artwork)
    }

    func remainingCount(for artwork: Artwork, number: Int) -> Int {
        let progress = progress(for: artwork)
        if let remoteCount = progress.remainingCounts?[number] {
            return remoteCount
        }
        return ColoringEngine.remainingCount(for: number, artwork: artwork, progress: progress)
    }

    func inProgressWorks() -> [InProgressWork] {
        progressByArtworkID.values
            .filter { !$0.isCompleted }
            .compactMap { progress in
                guard let artwork = try? dependencies.artworkRepository.artwork(id: progress.id) else { return nil }
                return InProgressWork(id: artwork.id, artwork: artwork, progress: progress)
            }
            .sorted { ($0.progress.lastOpenedAt ?? .distantPast) > ($1.progress.lastOpenedAt ?? .distantPast) }
    }

    func completedWorks() -> [InProgressWork] {
        progressByArtworkID.values
            .filter(\.isCompleted)
            .compactMap { progress in
                guard let artwork = try? dependencies.artworkRepository.artwork(id: progress.id) else { return nil }
                return InProgressWork(id: artwork.id, artwork: artwork, progress: progress)
            }
            .sorted { ($0.progress.completedAt ?? .distantPast) > ($1.progress.completedAt ?? .distantPast) }
    }

    func searchResults() -> [Artwork] {
        dependencies.artworkRepository.search(query: searchQuery, filter: filterState)
    }

    func artworks(for category: ArtworkCategory) -> [Artwork] {
        dependencies.artworkRepository.artworks(for: category, filter: filterState)
    }

    func allArtworks() -> [Artwork] {
        dependencies.artworkRepository.artworks(filter: filterState)
    }

    func isFavorite(_ artworkID: String) -> Bool {
        settings.favoriteArtworkIDs.contains(artworkID)
    }

    func canUseLanguage(_ option: LanguageOption) -> Bool {
        ["en", "vi"].contains(option.id)
    }

    private func loadProgress() async {
        do {
            progressByArtworkID = try await dependencies.progressRepository.loadProgress()
        } catch {
            enqueueSnackbar(
                SnackbarMessage(
                    style: .error,
                    title: "snackbar.error.sync.title".localized,
                    message: "snackbar.error.sync.message".localized,
                    actionTitle: "action.retry".localized,
                    actionKind: .retryLoad
                )
            )
        }
    }

    private func syncNotificationPreference() async {
        let current = await dependencies.notificationService.currentPreference()
        settings.notificationPreference = current == .notDetermined ? settings.notificationPreference : current
        persistSettings()
    }

    private func syncDeviceState() async {
        guard let (remoteSettings, remotePremiumState) = try? await dependencies.deviceStateService.loadSettings(deviceID: dependencies.deviceID) else {
            return
        }
        settings = remoteSettings
        premiumState = remotePremiumState
        AppLocalizer.setLanguage(settings.localeCode)
        persistSettings(syncRemote: false)
    }

    private func refreshDailyRewardsIfNeeded() async {
        if let reward = try? await dependencies.deviceStateService.claimDailyReward(deviceID: dependencies.deviceID) {
            settings = reward.settings
            persistSettings(syncRemote: false)
            if reward.awardedHints > 0 {
                enqueueSnackbar(
                    SnackbarMessage(
                        style: .info,
                        title: "snackbar.daily.title".localized,
                        message: "snackbar.daily.message".localized,
                        actionTitle: nil,
                        actionKind: nil
                    )
                )
            }
            return
        }

        let now = Date()
        if let lastRefill = settings.lastHintRefillDate, lastRefill.isSameCalendarDay(as: now) {
            return
        }
        settings.hintBalance += 3
        settings.lastHintRefillDate = now
        persistSettings()

        enqueueSnackbar(
            SnackbarMessage(
                style: .info,
                title: "snackbar.daily.title".localized,
                message: "snackbar.daily.message".localized,
                actionTitle: nil,
                actionKind: nil
            )
        )
    }

    @discardableResult
    private func ensureProgress(for artwork: Artwork) -> ArtworkProgress {
        if let existing = progressByArtworkID[artwork.id] {
            return existing
        }
        let initial = ColoringEngine.makeDefaultProgress(for: artwork)
        progressByArtworkID[artwork.id] = initial
        persistProgress()
        return initial
    }

    private func updateProgress(_ progress: ArtworkProgress, for artworkID: String, persist: Bool = true) {
        var updated = progress
        if updated.startedAt == nil {
            updated.startedAt = Date()
        }
        if updated.completedAt == nil, let startedAt = updated.startedAt {
            updated.elapsedSeconds = max(updated.elapsedSeconds, Date().timeIntervalSince(startedAt))
        }
        progressByArtworkID[artworkID] = updated
        if persist {
            persistProgress()
        }
    }

    private func persistProgress() {
        let snapshot = progressByArtworkID
        Task {
            try? await dependencies.progressRepository.saveProgress(snapshot)
        }
    }

    private func persistSettings(syncRemote: Bool = true) {
        dependencies.settingsRepository.saveSettings(settings)
        guard syncRemote else { return }
        let settings = settings
        let premiumState = premiumState
        Task {
            _ = try? await dependencies.deviceStateService.saveSettings(
                deviceID: dependencies.deviceID,
                settings: settings,
                premiumState: premiumState
            )
        }
    }

    private func enqueueSnackbar(_ message: SnackbarMessage) {
        snackbarQueue.append(message)
        guard snackbarTask == nil else { return }

        snackbarTask = Task { @MainActor [weak self] in
            guard let self else { return }
            while !self.snackbarQueue.isEmpty {
                let next = self.snackbarQueue.removeFirst()
                self.snackbar = next
                try? await Task.sleep(for: next.actionKind == nil ? .seconds(2) : .seconds(4))
                if self.snackbar?.id == next.id {
                    self.snackbar = nil
                }
                try? await Task.sleep(for: .milliseconds(250))
            }
            self.snackbarTask = nil
        }
    }
}
