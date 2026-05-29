import CoreGraphics
import Foundation
import Testing
@testable import VarmetaColoring

struct VarmetaColoringUnitTests {
    @Test
    func searchFindsMandalaArtworks() async throws {
        let repository = InMemoryArtworkRepository()
        let results = try await repository.search(query: "mandala", filter: .default)

        #expect(results.isEmpty == false)
        #expect(results.contains(where: { $0.id == "mandala-starlight" }))
    }

    @Test
    func difficultyFiltersLimitCategoryResults() {
        let repository = InMemoryArtworkRepository()
        let filters = FilterState(
            selectedDifficulties: [.easy],
            selectedColorRanges: [.oneToTwenty, .twentyOneToFifty, .fiftyOneToOneHundred, .overOneHundred],
            sort: .mostPopular
        )

        let results = repository.artworks(for: .animals, filter: filters)

        #expect(results.allSatisfy { $0.difficulty == .easy })
    }

    @Test
    func representativeArtworkUsesNewestArtworkInCategory() {
        let repository = InMemoryArtworkRepository()

        let artwork = repository.representativeArtwork(for: .animals)

        #expect(artwork?.id == "carnival-cat")
    }

    @Test
    func coloringEngineSupportsFillUndoAndCompletion() {
        let artwork = SeedData.artworks.first(where: { $0.id == "moonlit-forest" })!
        var progress = ColoringEngine.makeDefaultProgress(for: artwork)

        for region in artwork.regions {
            progress.currentColorNumber = region.number
            let result = ColoringEngine.applyTap(on: region.id, selectedNumber: region.number, artwork: artwork, progress: progress)
            progress = result.progress
        }

        #expect(ColoringEngine.isCompleted(artwork: artwork, progress: progress))
        #expect(progress.completedAt != nil)
        #expect(progress.currentColorNumber == artwork.regions.last?.number)

        let undone = ColoringEngine.undo(artwork: artwork, progress: progress)
        #expect(undone.filledRegionIDs.count == artwork.regions.count - 1)
    }

    @Test
    func settingsRepositoryPersistsAppearanceAndLocale() {
        let suiteName = "HuelyUnitTests-\(UUID().uuidString)"
        let suite = UserDefaults(suiteName: suiteName)!
        defer { suite.removePersistentDomain(forName: suiteName) }

        let repository = UserDefaultsSettingsRepository(defaults: suite)
        var settings = AppSettings.default
        settings.appearance = .dark
        settings.localeCode = "vi"
        repository.saveSettings(settings)

        let loaded = repository.loadSettings()
        #expect(loaded.appearance == .dark)
        #expect(loaded.localeCode == "vi")
    }

    @Test
    func subscriptionServiceUnlocksPremium() {
        let suiteName = "HuelyPremiumTests-\(UUID().uuidString)"
        let suite = UserDefaults(suiteName: suiteName)!
        defer { suite.removePersistentDomain(forName: suiteName) }

        let service = LocalSubscriptionService(defaults: suite)
        #expect(service.currentState().isPremiumUnlocked == false)
        service.unlockPremium(source: .profile)
        #expect(service.currentState().isPremiumUnlocked == true)
    }

    @Test
    func progressRepositoryRoundTrips() async throws {
        let directory = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent(UUID().uuidString, isDirectory: true)
        let repository = FileProgressRepository(baseDirectory: directory)
        let artwork = SeedData.artworks.first!
        var progress = ColoringEngine.makeDefaultProgress(for: artwork)
        progress.fillMode = .sourceImage

        try await repository.saveProgress([artwork.id: progress])
        let loaded = try await repository.loadProgress()

        #expect(loaded[artwork.id]?.currentColorNumber == progress.currentColorNumber)
        #expect(loaded[artwork.id]?.fillMode == .sourceImage)
    }

    @Test
    func artworkProgressDefaultsMissingFillModeToPalette() throws {
        let data = """
        {
          "id": "remote-svg",
          "filledRegionIDs": ["facet-a"],
          "currentColorNumber": 1,
          "lockedColorNumber": null,
          "zoomScale": 1,
          "canvasOffsetX": 0,
          "canvasOffsetY": 0,
          "totalTaps": 3,
          "elapsedSeconds": 12,
          "undoStack": []
        }
        """.data(using: .utf8)!

        let progress = try JSONDecoder.iso8601.decode(ArtworkProgress.self, from: data)

        #expect(progress.fillMode == .palette)
        #expect(progress.filledRegionIDs == Set(["facet-a"]))
    }

    @Test
    func fillModeToggleDoesNotChangeProgressState() {
        let artwork = SeedData.artworks.first!
        var progress = ColoringEngine.makeDefaultProgress(for: artwork)
        progress.filledRegionIDs = ["region-1"]
        progress.currentColorNumber = 2
        progress.lockedColorNumber = 2
        progress.undoStack = [
            ArtworkProgressSnapshot(
                filledRegionIDs: [],
                currentColorNumber: 2,
                lockedColorNumber: 2
            )
        ]

        let originalFilled = progress.filledRegionIDs
        let originalCurrent = progress.currentColorNumber
        let originalLocked = progress.lockedColorNumber
        let originalUndoStack = progress.undoStack
        progress.fillMode = .sourceImage

        #expect(progress.fillMode == .sourceImage)
        #expect(progress.filledRegionIDs.isEmpty)
        #expect(progress.currentColorNumber == originalCurrent)
        #expect(progress.lockedColorNumber == originalLocked)
        #expect(progress.undoStack == originalUndoStack)
        progress.fillMode = .palette
        #expect(progress.filledRegionIDs == originalFilled)
    }

    @Test
    func svgApplyStateScriptIncludesFillModeAndSourceImage() {
        let palette = [PaletteColor(id: 1, nameKey: "1", hex: "#112233")]
        let sourceURL = URL(string: "https://example.com/original.png")!

        let paletteScript = SVGArtworkCanvasView.applyStateScript(
            filledRegionIDs: ["facet-a"],
            palette: palette,
            fillMode: .palette,
            sourceImageURL: sourceURL,
            currentColorNumber: 1
        )
        let sourceScript = SVGArtworkCanvasView.applyStateScript(
            filledRegionIDs: ["facet-a"],
            palette: palette,
            fillMode: .sourceImage,
            sourceImageURL: sourceURL,
            currentColorNumber: 1
        )
        let deltaScript = SVGArtworkCanvasView.applyDeltaStateScript(
            addedRegionIDs: ["facet-b"],
            removedRegionIDs: ["facet-a"],
            palette: palette,
            fillMode: .palette,
            sourceImageURL: sourceURL,
            currentColorNumber: 1
        )

        #expect(paletteScript.contains("\"palette\""))
        #expect(paletteScript.contains("#112233"))
        #expect(sourceScript.contains("\"sourceImage\""))
        #expect(sourceScript.contains("https:\\/\\/example.com\\/original.png"))
        #expect(deltaScript.contains("huelyApplyDeltaState"))
        #expect(deltaScript.contains("facet-a"))
        #expect(deltaScript.contains("facet-b"))
        #expect(deltaScript.contains("#112233"))
    }

    @Test
    func svgViewportScriptUsesNormalizedCanvasWindow() {
        let canvasRect = CGRect(x: 0, y: 0, width: 300, height: 400)
        let artRect = CGRect(x: -150, y: -100, width: 600, height: 800)
        let viewport = SVGArtworkCanvasView.viewport(in: canvasRect, for: artRect)
        let script = SVGArtworkCanvasView.applyViewportScript(viewport)

        #expect(viewport.normalizedX == 0.25)
        #expect(viewport.normalizedY == 0.125)
        #expect(viewport.normalizedWidth == 0.5)
        #expect(viewport.normalizedHeight == 0.5)
        #expect(script.contains("huelyApplyViewport"))
        #expect(script.contains("0.25"))
    }

    @Test
    func svgDeltaRegionIDsDetectsIncrementalAndResetChanges() {
        let added = SVGArtworkCanvasView.deltaRegionIDs(previous: ["facet-a"], current: ["facet-a", "facet-b"])
        let removed = SVGArtworkCanvasView.deltaRegionIDs(previous: ["facet-a", "facet-b"], current: ["facet-b"])
        let unchanged = SVGArtworkCanvasView.deltaRegionIDs(previous: ["facet-a"], current: ["facet-a"])
        let resetLike = SVGArtworkCanvasView.deltaRegionIDs(previous: ["facet-a", "facet-b", "facet-c"], current: [])

        #expect(added.addedRegionIDs == ["facet-b"])
        #expect(added.removedRegionIDs.isEmpty)
        #expect(added.shouldUseFullSync == false)
        #expect(removed.addedRegionIDs.isEmpty)
        #expect(removed.removedRegionIDs == ["facet-a"])
        #expect(removed.shouldUseFullSync == false)
        #expect(unchanged.isEmpty)
        #expect(resetLike.removedRegionIDs == ["facet-a", "facet-b", "facet-c"])
        #expect(resetLike.shouldUseFullSync)
    }

    @Test
    func apiImageDTODecodesAndMapsToArtwork() throws {
        let data = """
        {
          "image_id": "potrait",
          "name": "Portrait Study",
          "category": "People",
          "description": "A remote image",
          "difficulty_level": "Medium",
          "image_url": "https://imagen.var-meta.com/coloringapp/content/images/potrait/image.svg",
          "thumbnail_url": "https://imagen.var-meta.com/coloringapp/content/images/potrait/original.png",
          "preview_url": "https://imagen.var-meta.com/coloringapp/content/images/potrait/original.png",
          "estimated_minutes": 14,
          "is_premium": true,
          "tags": ["portrait", "study"],
          "is_new_this_week": true,
          "is_trending": false,
          "is_daily_pick": true,
          "popularity": 42,
          "created_at": "2026-05-01T08:00:00Z",
          "share_url": "https://imagen.var-meta.com/coloringapp/share/images/potrait",
          "width": 1024,
          "height": 768,
          "palette_entries": [
            {"color_index": 3, "hex": "#112233", "rgb": [17, 34, 51]}
          ]
        }
        """.data(using: .utf8)!

        let dto = try JSONDecoder.api.decode(APIImageDTO.self, from: data)
        let artwork = dto.artwork(baseURL: URL(string: "https://imagen.var-meta.com/coloringapp")!)

        #expect(artwork.id == "potrait")
        #expect(artwork.titleKey == "Portrait Study")
        #expect(artwork.estimatedMinutes == 14)
        #expect(artwork.isPremium)
        #expect(artwork.palette.first?.id == 3)
        #expect(artwork.palette.first?.hex == "#112233")
        #expect(artwork.imageURL?.absoluteString == "https://imagen.var-meta.com/coloringapp/content/images/potrait/image.svg")
        #expect(artwork.imageWidth == 1024)
        #expect(artwork.imageHeight == 768)
        #expect(artwork.shareURL?.absoluteString == "https://imagen.var-meta.com/coloringapp/share/images/potrait")
    }

    @Test
    func apiImageDTODecodesCreatedAtWithFractionalSeconds() throws {
        let data = """
        {
          "image_id": "autumn_demo",
          "name": "Autumn Demo",
          "category": "Landscape",
          "description": "Demo",
          "difficulty_level": "Medium",
          "image_url": "/coloringapp/content/images/autumn_demo/image.svg",
          "thumbnail_url": "/coloringapp/content/images/autumn_demo/original.png",
          "preview_url": "/coloringapp/content/images/autumn_demo/preview.png",
          "estimated_minutes": 15,
          "is_premium": false,
          "tags": [],
          "is_new_this_week": false,
          "is_trending": false,
          "is_daily_pick": false,
          "popularity": 0,
          "created_at": "2026-05-05T04:33:31.104373+00:00",
          "share_url": "/coloringapp/share/images/autumn_demo",
          "width": 896,
          "height": 1152,
          "palette_entries": []
        }
        """.data(using: .utf8)!

        let dto = try JSONDecoder.api.decode(APIImageDTO.self, from: data)

        let calendar = Calendar(identifier: .gregorian)
        var utc = DateComponents()
        utc.timeZone = TimeZone(secondsFromGMT: 0)
        utc.year = 2026
        utc.month = 5
        utc.day = 5
        utc.hour = 4
        utc.minute = 33
        utc.second = 31
        let expectedStart = calendar.date(from: utc)!
        #expect(dto.createdAt != nil)
        #expect(dto.createdAt! >= expectedStart)
        #expect(dto.createdAt! < expectedStart.addingTimeInterval(1))
    }

    @Test
    func apiClientBuildsURLsWithQueryItems() throws {
        let url = APIClient.makeURL(
            baseURL: URL(string: "https://imagen.var-meta.com/coloringapp")!,
            path: "/api/images",
            queryItems: [
                URLQueryItem(name: "search", value: "cat mandala"),
                URLQueryItem(name: "sort", value: "popular")
            ]
        )
        let components = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false))

        #expect(components.scheme == "https")
        #expect(components.host == "imagen.var-meta.com")
        #expect(components.path == "/coloringapp/api/images")
        #expect(components.queryItems?.contains(URLQueryItem(name: "search", value: "cat mandala")) == true)
        #expect(components.queryItems?.contains(URLQueryItem(name: "sort", value: "popular")) == true)
    }

    @Test
    func remoteRepositorySearchUsesAPIAndCachesResults() async throws {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [MockURLProtocol.self]
        let session = URLSession(configuration: configuration)
        let apiClient = APIClient(baseURL: URL(string: "https://example.com/coloringapp")!, session: session)
        let repository = RemoteArtworkRepository(apiClient: apiClient)
        defer { MockURLProtocol.requestHandler = nil }
        MockURLProtocol.requestHandler = { request in
            let requestURL = try #require(request.url)
            let components = try #require(URLComponents(url: requestURL, resolvingAgainstBaseURL: false))
            #expect(components.path == "/coloringapp/api/images")
            #expect(components.queryItems?.contains(URLQueryItem(name: "search", value: "portrait")) == true)
            #expect(components.queryItems?.contains(URLQueryItem(name: "sort", value: "popular")) == true)
            let data = """
            [
              {
                "image_id": "remote-portrait",
                "name": "Remote Portrait",
                "category": "People",
                "description": "Portrait from API",
                "difficulty_level": "Medium",
                "image_url": "/coloringapp/content/images/remote-portrait/image.svg",
                "thumbnail_url": "/coloringapp/content/images/remote-portrait/original.png",
                "preview_url": "/coloringapp/content/images/remote-portrait/preview.png",
                "estimated_minutes": 18,
                "is_premium": false,
                "tags": ["portrait"],
                "is_new_this_week": false,
                "is_trending": true,
                "is_daily_pick": false,
                "popularity": 30,
                "created_at": "2026-05-01T08:00:00Z",
                "share_url": "/coloringapp/share/images/remote-portrait",
                "width": 1024,
                "height": 768,
                "palette_entries": [
                  {"color_index": 1, "hex": "#112233", "rgb": [17, 34, 51]}
                ]
              }
            ]
            """.data(using: .utf8)!
            let response = HTTPURLResponse(
                url: requestURL,
                statusCode: 200,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            )!
            return (response, data)
        }

        let results = try await repository.search(query: " portrait ", filter: .default)
        let cached = try repository.artwork(id: "remote-portrait")

        #expect(results.map(\.id) == ["remote-portrait"])
        #expect(cached.titleKey == "Remote Portrait")
        #expect(cached.thumbnailURL?.absoluteString == "https://example.com/coloringapp/content/images/remote-portrait/original.png")
    }

    @Test
    func apiImageDTOResolvesRelativeURLsAgainstAPIBase() throws {
        let data = """
        {
          "image_id": "potrait",
          "name": "Portrait Study",
          "category": "People",
          "description": "A remote image",
          "difficulty_level": "Medium",
          "image_url": "/coloringapp/content/images/potrait/image.svg",
          "thumbnail_url": "/coloringapp/content/images/potrait/original.png",
          "preview_url": "/coloringapp/content/images/potrait/original.png",
          "estimated_minutes": 14,
          "is_premium": false,
          "tags": [],
          "is_new_this_week": false,
          "is_trending": false,
          "is_daily_pick": false,
          "popularity": 0,
          "created_at": null,
          "share_url": "/coloringapp/share/images/potrait",
          "width": 1024,
          "height": 768,
          "palette_entries": []
        }
        """.data(using: .utf8)!

        let dto = try JSONDecoder.api.decode(APIImageDTO.self, from: data)
        let artwork = dto.artwork(baseURL: URL(string: "https://imagen.var-meta.com/coloringapp")!)

        #expect(artwork.thumbnailURL?.absoluteString == "https://imagen.var-meta.com/coloringapp/content/images/potrait/original.png")
        #expect(artwork.previewURL?.absoluteString == "https://imagen.var-meta.com/coloringapp/content/images/potrait/original.png")
        #expect(artwork.imageURL?.absoluteString == "https://imagen.var-meta.com/coloringapp/content/images/potrait/image.svg")
        #expect(artwork.shareURL?.absoluteString == "https://imagen.var-meta.com/coloringapp/share/images/potrait")
    }

    @Test
    func apiImageDTOSkipsMalformedPaletteEntries() throws {
        let data = """
        {
          "image_id": "blossoms_sunset",
          "name": "Blossoms",
          "category": "Landscape",
          "description": "A remote image",
          "difficulty_level": "Hard",
          "image_url": "/coloringapp/content/images/blossoms_sunset/image.svg",
          "thumbnail_url": "/coloringapp/content/images/blossoms_sunset/original.png",
          "preview_url": "/coloringapp/content/images/blossoms_sunset/preview.png",
          "estimated_minutes": 30,
          "is_premium": false,
          "tags": [],
          "is_new_this_week": true,
          "is_trending": true,
          "is_daily_pick": false,
          "popularity": 0,
          "created_at": "2026-05-06T00:00:00+00:00",
          "share_url": "/coloringapp/share/images/blossoms_sunset",
          "width": 8192,
          "height": 8192,
          "palette_entries": [
            {"colorIndex": "additionalProp1"},
            {"colorIndex": 7, "hex": "#AABBCC", "rgb": [170, 187, 204]}
          ]
        }
        """.data(using: .utf8)!

        let dto = try JSONDecoder.api.decode(APIImageDTO.self, from: data)
        let artwork = dto.artwork(baseURL: URL(string: "https://imagen.var-meta.com/coloringapp")!)

        #expect(dto.paletteEntries.count == 1)
        #expect(artwork.palette.count == 1)
        #expect(artwork.palette.first?.id == 7)
        #expect(artwork.palette.first?.hex == "#AABBCC")
    }

    @Test
    func svgColoringUsesFacetColorIndexForLocalProgress() {
        let artwork = Artwork(
            id: "remote-svg",
            titleKey: "Remote SVG",
            subtitleKey: "",
            category: .mandalas,
            difficulty: .easy,
            estimatedMinutes: 5,
            isPremium: false,
            accentHex: "#112233",
            tags: [],
            palette: [
                PaletteColor(id: 1, nameKey: "1", hex: "#112233"),
                PaletteColor(id: 2, nameKey: "2", hex: "#445566")
            ],
            regions: [],
            isNewThisWeek: false,
            isTrending: false,
            isDailyPick: false,
            popularity: 0,
            createdAt: Date(),
            imageURL: URL(string: "https://example.com/image.svg")
        )
        var progress = ColoringEngine.makeDefaultProgress(for: artwork)
        progress.regionColorNumbers = ["facet-a": 1, "facet-b": 2]
        progress.currentColorNumber = 1

        let wrong = ColoringEngine.applyFacetTap(
            facetID: "facet-b",
            facetNumber: 2,
            selectedNumber: progress.currentColorNumber,
            artwork: artwork,
            progress: progress
        )
        #expect(wrong.feedback == .wrongColor(expected: 2))
        #expect(wrong.progress.filledRegionIDs.isEmpty)

        let filled = ColoringEngine.applyFacetTap(
            facetID: "facet-a",
            facetNumber: 1,
            selectedNumber: progress.currentColorNumber,
            artwork: artwork,
            progress: progress
        )
        #expect(filled.feedback == .filled(regionID: "facet-a"))
        #expect(filled.progress.filledRegionIDs == Set(["facet-a"]))
        #expect(filled.progress.currentColorNumber == 2)
        #expect(filled.progress.remainingCounts?[1] == 0)
        #expect(filled.progress.remainingCounts?[2] == 1)

        let undone = ColoringEngine.undo(artwork: artwork, progress: filled.progress)
        #expect(undone.filledRegionIDs.isEmpty)
        #expect(undone.remainingCounts?[1] == 1)
    }

    @Test
    func fillingOneRegionKeepsCurrentColorWhenMoreRegionsRemain() {
        let artwork = Artwork(
            id: "remote-svg-multiple-regions",
            titleKey: "Remote SVG",
            subtitleKey: "",
            category: .mandalas,
            difficulty: .easy,
            estimatedMinutes: 5,
            isPremium: false,
            accentHex: "#112233",
            tags: [],
            palette: [
                PaletteColor(id: 1, nameKey: "1", hex: "#112233"),
                PaletteColor(id: 2, nameKey: "2", hex: "#445566")
            ],
            regions: [],
            isNewThisWeek: false,
            isTrending: false,
            isDailyPick: false,
            popularity: 0,
            createdAt: Date(),
            imageURL: URL(string: "https://example.com/image.svg")
        )
        var progress = ColoringEngine.makeDefaultProgress(for: artwork)
        progress.regionColorNumbers = ["facet-a": 1, "facet-b": 1, "facet-c": 2]
        progress.currentColorNumber = 1

        let filled = ColoringEngine.applyFacetTap(
            facetID: "facet-a",
            facetNumber: 1,
            selectedNumber: progress.currentColorNumber,
            artwork: artwork,
            progress: progress
        )

        #expect(filled.feedback == .filled(regionID: "facet-a"))
        #expect(filled.progress.currentColorNumber == 1)
        #expect(filled.progress.remainingCounts?[1] == 1)
        #expect(filled.progress.remainingCounts?[2] == 1)
    }

    @Test
    func hintTargetsOnlyUnfilledRegionForSelectedColor() {
        let artwork = Artwork(
            id: "hint-artwork",
            titleKey: "Hint",
            subtitleKey: "Test",
            category: .mandalas,
            difficulty: .easy,
            estimatedMinutes: 1,
            isPremium: false,
            accentHex: "#FFFFFF",
            tags: [],
            palette: [
                PaletteColor(id: 1, nameKey: "1", hex: "#112233"),
                PaletteColor(id: 2, nameKey: "2", hex: "#445566")
            ],
            regions: [
                ColorRegion(id: "region-1", number: 1, shape: .rectangle(x: 0, y: 0, width: 0.5, height: 0.5, cornerRadius: 0)),
                ColorRegion(id: "region-2", number: 2, shape: .rectangle(x: 0.5, y: 0.5, width: 0.5, height: 0.5, cornerRadius: 0))
            ],
            isNewThisWeek: false,
            isTrending: false,
            isDailyPick: false,
            popularity: 0,
            createdAt: Date()
        )
        var progress = ColoringEngine.makeDefaultProgress(for: artwork)

        #expect(ColoringEngine.consumeHint(artwork: artwork, progress: progress, selectedNumber: 2) == "region-2")

        progress.filledRegionIDs = ["region-2"]
        #expect(ColoringEngine.consumeHint(artwork: artwork, progress: progress, selectedNumber: 2) == nil)
        #expect(ColoringEngine.consumeHint(artwork: artwork, progress: progress, selectedNumber: 1) == "region-1")
    }

    @Test
    func apiDeviceSettingsDTODecodesAppAndPremiumState() throws {
        let data = """
        {
          "device_id": "device-1",
          "locale_code": "vi",
          "appearance": "dark",
          "notification_preference": "enabled",
          "has_completed_onboarding": true,
          "recent_searches": ["cat"],
          "favorite_image_ids": ["potrait"],
          "selected_language_code": "vi",
          "hint_balance": 5,
          "last_hint_refill_date": "2026-05-05",
          "streak_count": 3,
          "is_premium_unlocked": true,
          "premium_source": "restore"
        }
        """.data(using: .utf8)!

        let dto = try JSONDecoder.api.decode(APIDeviceSettingsDTO.self, from: data)
        let settings = dto.appSettings()
        let premium = dto.premiumState()

        #expect(settings.localeCode == "vi")
        #expect(settings.appearance == .dark)
        #expect(settings.notificationPreference == .enabled)
        #expect(settings.favoriteArtworkIDs == Set(["potrait"]))
        #expect(settings.hintBalance == 5)
        #expect(settings.streakCount == 3)
        #expect(premium.isPremiumUnlocked)
        #expect(premium.lastSource == .restore)
    }

    @Test
    func imagePixelCoordinateMapsDisplayedTapToBackendPixel() {
        let rect = CGRect(x: 10, y: 20, width: 200, height: 100)
        let center = imagePixelCoordinate(
            from: CGPoint(x: 110, y: 70),
            in: rect,
            imageWidth: 1000,
            imageHeight: 500
        )
        let edge = imagePixelCoordinate(
            from: CGPoint(x: 209.999, y: 119.999),
            in: rect,
            imageWidth: 1000,
            imageHeight: 500
        )
        let outside = imagePixelCoordinate(
            from: CGPoint(x: 9, y: 70),
            in: rect,
            imageWidth: 1000,
            imageHeight: 500
        )

        #expect(center?.x == 500)
        #expect(center?.y == 250)
        #expect(edge?.x == 999)
        #expect(edge?.y == 499)
        #expect(outside == nil)
    }
}

final class MockURLProtocol: URLProtocol {
    static var requestHandler: ((URLRequest) throws -> (HTTPURLResponse, Data))?

    override class func canInit(with request: URLRequest) -> Bool {
        true
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        guard let requestHandler = Self.requestHandler else {
            client?.urlProtocol(self, didFailWithError: AppError.persistenceFailure)
            return
        }

        do {
            let (response, data) = try requestHandler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}
