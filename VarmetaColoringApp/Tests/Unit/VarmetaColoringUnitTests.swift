import CoreGraphics
import Foundation
import Testing
@testable import VarmetaColoring

struct VarmetaColoringUnitTests {
    @Test
    func searchFindsMandalaArtworks() {
        let repository = InMemoryArtworkRepository()
        let results = repository.search(query: "mandala", filter: .default)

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
        let progress = ColoringEngine.makeDefaultProgress(for: artwork)

        try await repository.saveProgress([artwork.id: progress])
        let loaded = try await repository.loadProgress()

        #expect(loaded[artwork.id]?.currentColorNumber == progress.currentColorNumber)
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
        #expect(artwork.imageWidth == 1024)
        #expect(artwork.imageHeight == 768)
        #expect(artwork.shareURL?.absoluteString == "https://imagen.var-meta.com/coloringapp/share/images/potrait")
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
        #expect(artwork.shareURL?.absoluteString == "https://imagen.var-meta.com/coloringapp/share/images/potrait")
    }

    @Test
    func apiSessionDTODecodesRenderURLAndMapsProgress() throws {
        let data = """
        {
          "session_id": "11111111-1111-1111-1111-111111111111",
          "image_id": "potrait",
          "current_step": 2,
          "render_url": "https://imagen.var-meta.com/coloringapp/content/sessions/11111111-1111-1111-1111-111111111111/step_2.png",
          "status": "On-going",
          "completeness_percentage": 50,
          "width": 100,
          "height": 80,
          "filled_segment_count": 2,
          "total_segment_count": 4,
          "remaining_counts": {"1": 2, "3": 0},
          "current_color_index": null,
          "canvas_state": {
            "zoom_scale": 1.5,
            "canvas_offset_x": 8,
            "canvas_offset_y": -4
          }
        }
        """.data(using: .utf8)!

        let dto = try JSONDecoder.api.decode(APISessionDTO.self, from: data)
        let progress = dto.progress(baseURL: URL(string: "https://imagen.var-meta.com/coloringapp")!)

        #expect(progress.sessionID == "11111111-1111-1111-1111-111111111111")
        #expect(progress.renderURL?.absoluteString.contains("step_2.png") == true)
        #expect(progress.imageWidth == 100)
        #expect(progress.imageHeight == 80)
        #expect(progress.completionPercentage == 50)
        #expect(progress.remainingCounts?[1] == 2)
        #expect(progress.currentColorNumber == 1)
        #expect(progress.zoomScale == 1.5)
        #expect(progress.canvasOffsetX == 8)
        #expect(progress.canvasOffsetY == -4)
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
